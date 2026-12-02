import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum SpeechLanguage {
  enIn('en_IN', 'EN', 'English'),
  taIn('ta_IN', 'TA', 'Tamil');

  const SpeechLanguage(this.localePrefix, this.shortLabel, this.displayName);

  final String localePrefix;
  final String shortLabel;
  final String displayName;
}

enum SpeechStartStatus {
  started,
  permissionDenied,
  permissionPermanentlyDenied,
  serviceUnavailable,
  error,
}

class SpeechStartResult {
  const SpeechStartResult({required this.status, this.message});

  final SpeechStartStatus status;
  final String? message;

  bool get isStarted => status == SpeechStartStatus.started;
}

/// Manages English push-to-talk speech recognition without storing raw audio.
/// Requests microphone permission only when the user initiates voice input.
class SpeechService {
  SpeechService({SpeechToText? speechToText})
    : _speech = speechToText ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  bool _isListening = false;
  bool _disposed = false;
  bool _startCancelled = false;
  bool _suppressCallbacks = false;
  String _latestWords = '';
  Timer? _durationTimer;
  int _elapsedSeconds = 0;

  ValueChanged<String>? _onTranscript;
  ValueChanged<int>? _onDurationChanged;
  ValueChanged<bool>? _onListeningChanged;
  ValueChanged<String>? _onError;
  VoidCallback? _onEmptyResult;

  bool get isListening => _isListening;
  int get elapsedSeconds => _elapsedSeconds;

  /// Requests microphone permission lazily, initializes speech recognition,
  /// and begins listening in the requested [language] (`en-IN` or `ta-IN`).
  /// Falls back to English if `ta-IN` is unavailable on the device.
  Future<SpeechStartResult> startListening({
    SpeechLanguage language = SpeechLanguage.enIn,
    required ValueChanged<String> onTranscript,
    required ValueChanged<int> onDurationChanged,
    required ValueChanged<bool> onListeningChanged,
    required ValueChanged<String> onError,
    required VoidCallback onEmptyResult,
  }) async {
    if (_disposed) {
      return const SpeechStartResult(
        status: SpeechStartStatus.error,
        message: 'Speech service has been disposed.',
      );
    }

    _onTranscript = onTranscript;
    _onDurationChanged = onDurationChanged;
    _onListeningChanged = onListeningChanged;
    _onError = onError;
    _onEmptyResult = onEmptyResult;
    _startCancelled = false;
    _suppressCallbacks = false;

    try {
      final permStatus = await Permission.microphone.request();
      if (_disposed || _startCancelled) {
        return const SpeechStartResult(status: SpeechStartStatus.error);
      }
      if (permStatus.isPermanentlyDenied) {
        return const SpeechStartResult(
          status: SpeechStartStatus.permissionPermanentlyDenied,
          message: 'Microphone permission is permanently denied. Enable it in App Settings or type your request below.',
        );
      }
      if (!permStatus.isGranted) {
        return const SpeechStartResult(
          status: SpeechStartStatus.permissionDenied,
          message: 'Microphone permission was denied. Text input remains fully available.',
        );
      }

      if (!_initialized) {
        final available = await _speech.initialize(
          onStatus: _handleStatus,
          onError: _handleError,
        );
        if (_disposed || _startCancelled) {
          return const SpeechStartResult(status: SpeechStartStatus.error);
        }
        if (!available) {
          return const SpeechStartResult(
            status: SpeechStartStatus.serviceUnavailable,
            message: 'Speech recognition is unavailable on this device. Please type your request instead.',
          );
        }
        _initialized = true;
      }

      final (localeId, fallbackNote) = await _resolveLocaleId(language);
      if (_disposed || _startCancelled) {
        return const SpeechStartResult(status: SpeechStartStatus.error);
      }
      if (fallbackNote != null) {
        _onError?.call(fallbackNote);
      }
      _latestWords = '';
      _elapsedSeconds = 0;
      _onDurationChanged?.call(0);
      _setListening(true);
      _startTimer();

      await _speech.listen(
        onResult: _handleResult,
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );

      return const SpeechStartResult(status: SpeechStartStatus.started);
    } catch (_) {
      _stopTimer();
      _setListening(false);
      return const SpeechStartResult(
        status: SpeechStartStatus.serviceUnavailable,
        message: 'Could not start speech recognition on this device. You can continue using text input.',
      );
    }
  }

  Future<(String, String?)> _resolveLocaleId(SpeechLanguage language) async {
    try {
      final locales = await _speech.locales();
      if (language == SpeechLanguage.taIn) {
        for (final locale in locales) {
          final id = locale.localeId.toLowerCase().replaceAll('-', '_');
          if (id == 'ta_in' || id.startsWith('ta_in')) {
            return (locale.localeId, null);
          }
        }
        for (final locale in locales) {
          if (locale.localeId.toLowerCase().startsWith('ta')) {
            return (locale.localeId, null);
          }
        }
        final fallback = await _resolveEnglishLocaleId(locales);
        return (
          fallback,
          'Tamil voice recognition is unavailable on this device. Using English voice; Tamil & Tanglish text input remain available.',
        );
      }
      return (await _resolveEnglishLocaleId(locales), null);
    } catch (_) {
      return (language == SpeechLanguage.taIn ? 'ta_IN' : 'en_IN', null);
    }
  }

  Future<String> _resolveEnglishLocaleId([List<LocaleName>? cached]) async {
    try {
      final locales = cached ?? await _speech.locales();
      for (final locale in locales) {
        final id = locale.localeId.toLowerCase().replaceAll('-', '_');
        if (id.startsWith('en_in')) {
          return locale.localeId;
        }
      }
      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith('en')) {
          return locale.localeId;
        }
      }
    } catch (_) {}
    return 'en_IN';
  }

  /// Stops active listening gracefully (or cancels immediately on background).
  Future<void> stopListening({
    bool notifyIfEmpty = true,
    bool cancel = false,
  }) async {
    _startCancelled = true;
    if (cancel) {
      _suppressCallbacks = true;
    }
    _stopTimer();
    final wasListening = _isListening;
    _setListening(false);

    try {
      if (_speech.isListening) {
        if (cancel) {
          await _speech.cancel();
        } else {
          await _speech.stop();
        }
      }
    } catch (_) {}

    if (!cancel &&
        wasListening &&
        notifyIfEmpty &&
        _latestWords.trim().isEmpty) {
      _onEmptyResult?.call();
    }
  }

  void _handleResult(SpeechRecognitionResult result) {
    if (_suppressCallbacks) return;
    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) {
      _latestWords = words;
      _onTranscript?.call(words);
    }
    if (result.finalResult) {
      _stopTimer();
      _setListening(false);
      if (words.isEmpty) {
        _onEmptyResult?.call();
      }
    }
  }

  void _handleStatus(String status) {
    if (_suppressCallbacks) return;
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      final hadSession = _isListening;
      _stopTimer();
      _setListening(false);
      if (hadSession && _latestWords.trim().isEmpty) {
        _onEmptyResult?.call();
      }
    }
  }

  void _handleError(SpeechRecognitionError error) {
    if (_suppressCallbacks) return;
    final hadSession = _isListening;
    _stopTimer();
    _setListening(false);
    if (!hadSession) return;
    final msg = error.errorMsg.toLowerCase();
    if (msg.contains('no_match') || msg.contains('speech_timeout')) {
      _onEmptyResult?.call();
      return;
    }
    _onError?.call(
      'Speech recognition issue (${error.errorMsg}). You can try again or type your request.',
    );
  }

  void _startTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsedSeconds += 1;
      _onDurationChanged?.call(_elapsedSeconds);
    });
  }

  void _stopTimer() {
    _durationTimer?.cancel();
    _durationTimer = null;
  }

  void _setListening(bool value) {
    if (_isListening == value) return;
    _isListening = value;
    _onListeningChanged?.call(value);
  }

  /// Cancels any active session without permanently disabling this shared service.
  Future<void> cancelSession() async {
    _startCancelled = true;
    _stopTimer();
    _isListening = false;
    try {
      if (_speech.isListening) {
        await _speech.cancel();
      }
    } catch (_) {}
    _onTranscript = null;
    _onDurationChanged = null;
    _onListeningChanged = null;
    _onError = null;
    _onEmptyResult = null;
  }

  /// Releases timers and speech resources permanently.
  Future<void> dispose() async {
    _disposed = true;
    await cancelSession();
  }
}
