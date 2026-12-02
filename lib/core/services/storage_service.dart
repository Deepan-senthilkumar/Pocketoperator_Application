import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/chat_message_model.dart';
import '../constants/storage_keys.dart';

/// Abstraction over local key-value storage so production uses GetStorage
/// while unit tests can pass an isolated in-memory store.
class StorageService {
  StorageService({GetStorage? box, Uuid? uuid})
    : _box = box,
      _memory = box == null ? <String, dynamic>{} : null,
      _uuid = uuid ?? const Uuid();

  StorageService.inMemory({Uuid? uuid})
    : _box = null,
      _memory = <String, dynamic>{},
      _uuid = uuid ?? const Uuid();

  final GetStorage? _box;
  final Map<String, dynamic>? _memory;
  final Uuid _uuid;

  static Future<StorageService> init() async {
    await GetStorage.init(StorageKeys.boxName);
    return StorageService(box: GetStorage(StorageKeys.boxName));
  }

  T? _read<T>(String key) {
    final raw = _box != null ? _box.read(key) : _memory?[key];
    if (raw is T) return raw;
    return null;
  }

  Future<void> _write(String key, dynamic value) async {
    if (_box != null) {
      await _box.write(key, value);
    } else {
      _memory?[key] = value;
    }
  }

  Future<void> _remove(String key) async {
    if (_box != null) {
      await _box.remove(key);
    } else {
      _memory?.remove(key);
    }
  }

  /// Returns a stable persisted session ID across app restarts.
  String getOrCreateSessionId() {
    final existing = _read<String>(StorageKeys.sessionId);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing;
    }
    final generated = 'sess_${_uuid.v4()}';
    _write(StorageKeys.sessionId, generated);
    return generated;
  }

  String? getActiveProposalId() => _read<String>(StorageKeys.activeProposalId);

  Future<void> setActiveProposalId(String? proposalId) async {
    if (proposalId == null || proposalId.trim().isEmpty) {
      await _remove(StorageKeys.activeProposalId);
    } else {
      await _write(StorageKeys.activeProposalId, proposalId.trim());
    }
  }

  String? getActiveRunId() => _read<String>(StorageKeys.activeRunId);

  Future<void> setActiveRunId(String? runId) async {
    if (runId == null || runId.trim().isEmpty) {
      await _remove(StorageKeys.activeRunId);
      return;
    }
    final trimmed = runId.trim();
    await _write(StorageKeys.activeRunId, trimmed);
    await addRecentRunId(trimmed);
  }

  List<String> getRecentRunIds() {
    final raw = _box != null
        ? _box.read(StorageKeys.recentRunIds)
        : _memory?[StorageKeys.recentRunIds];
    if (raw is List) {
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    return const [];
  }

  Future<void> addRecentRunId(String runId) async {
    final current = getRecentRunIds().toList();
    current.remove(runId);
    current.insert(0, runId);
    if (current.length > 20) {
      current.removeRange(20, current.length);
    }
    await _write(StorageKeys.recentRunIds, current);
  }

  /// Returns `(proposalId, idempotencyKey)` if an in-flight confirmation key
  /// was saved prior to network completion.
  ({String proposalId, String idempotencyKey})? getPendingConfirmation() {
    final proposalId = _read<String>(StorageKeys.pendingConfirmProposalId);
    final key = _read<String>(StorageKeys.pendingIdempotencyKey);
    if (proposalId != null &&
        proposalId.isNotEmpty &&
        key != null &&
        key.isNotEmpty) {
      return (proposalId: proposalId, idempotencyKey: key);
    }
    return null;
  }

  /// Persists the idempotency key BEFORE sending confirmation so lost responses
  /// reuse the exact same key upon retry or app restart.
  Future<void> savePendingConfirmation({
    required String proposalId,
    required String idempotencyKey,
  }) async {
    await _write(StorageKeys.pendingConfirmProposalId, proposalId);
    await _write(StorageKeys.pendingIdempotencyKey, idempotencyKey);
  }

  Future<void> clearPendingConfirmation() async {
    await _remove(StorageKeys.pendingConfirmProposalId);
    await _remove(StorageKeys.pendingIdempotencyKey);
  }

  /// Loads persisted chat messages in chronological order.
  List<ChatMessageModel> getChatHistory() {
    final raw = _read<String>(StorageKeys.chatHistory);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final list = <ChatMessageModel>[];
      for (final item in decoded) {
        if (item is Map) {
          try {
            list.add(
              ChatMessageModel.fromJson(
                item.map((k, v) => MapEntry(k.toString(), v)),
              ),
            );
          } catch (_) {}
        }
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  /// Persists non-error chat messages locally (capped to the latest 100 turns).
  Future<void> saveChatHistory(List<ChatMessageModel> messages) async {
    final persistable = messages.where((m) => !m.isError).toList();
    final start = persistable.length > 100 ? persistable.length - 100 : 0;
    final trimmed = persistable.sublist(start);
    final encoded = jsonEncode(trimmed.map((m) => m.toJson()).toList());
    await _write(StorageKeys.chatHistory, encoded);
  }

  Map<String, dynamic>? readJsonMap(String key) {
    final raw = _box != null ? _box.read(key) : _memory?[key];
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<void> writeJsonMap(String key, Map<String, dynamic> map) async {
    await _write(key, jsonEncode(map));
  }

  Future<void> removeKey(String key) => _remove(key);
}
