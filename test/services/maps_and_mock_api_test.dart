import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_operator/core/errors/app_exception.dart';
import 'package:pocket_operator/core/services/maps_service.dart';
import 'package:pocket_operator/core/services/storage_service.dart';
import 'package:pocket_operator/data/models/agent_run_model.dart';
import 'package:pocket_operator/data/models/chat_request_model.dart';
import 'package:pocket_operator/data/models/chat_response_model.dart';
import 'package:pocket_operator/data/models/confirm_proposal_request_model.dart';
import 'package:pocket_operator/data/models/confirm_proposal_response_model.dart';
import 'package:pocket_operator/data/models/device_action_model.dart';
import 'package:pocket_operator/data/models/health_response_model.dart';
import 'package:pocket_operator/data/models/order_model.dart';
import 'package:pocket_operator/data/models/proposal_model.dart';
import 'package:pocket_operator/data/repositories/order_repository.dart';
import 'package:pocket_operator/data/services/api_service.dart';
import 'package:pocket_operator/data/services/mock_api_service.dart';

void main() {
  group('MockApiService & Catalog Rules', () {
    late StorageService storage;
    late MockApiService api;

    setUp(() {
      storage = StorageService.inMemory();
      api = MockApiService(storage: storage, simulatedLatency: Duration.zero);
    });

    test('selects Veg Lunch Box (m4) for veg <= 200 INR', () async {
      final res = await api.sendChat(
        const ChatRequestModel(
          sessionId: 's1',
          message: 'Find the cheapest vegetarian lunch for no more than 200 rupees. Prepare an order and then show me how to get there.',
          requestId: 'r1',
        ),
      );

      expect(res.type, ChatResponseType.proposal);
      expect(res.proposal, isNotNull);
      expect(res.proposal!.itemId, 'm4');
      expect(res.proposal!.itemName, 'Veg Lunch Box');
      expect(res.proposal!.total, 160);
      expect(res.proposal!.directionsRequested, isTrue);
    });

    test('selects Chicken Rice Bowl (m5) for non-veg <= 250 INR', () async {
      final res = await api.sendChat(
        const ChatRequestModel(
          sessionId: 's1',
          message: 'Find a non-vegetarian meal within 250 rupees.',
          requestId: 'r2',
        ),
      );

      expect(res.type, ChatResponseType.proposal);
      expect(res.proposal!.itemId, 'm5');
      expect(res.proposal!.vegetarian, isFalse);
      expect(res.proposal!.total, 190);
    });

    test(
      'asks follow-up clarification and retains preference across turns',
      () async {
        final turn1 = await api.sendChat(
          const ChatRequestModel(
            sessionId: 's_multi',
            message: 'Find me a vegetarian meal.',
            requestId: 'req_1',
          ),
        );
        expect(turn1.type, ChatResponseType.clarification);
        expect(turn1.proposal, isNull);

        final turn2 = await api.sendChat(
          const ChatRequestModel(
            sessionId: 's_multi',
            message: '200 rupees',
            requestId: 'req_2',
          ),
        );
        expect(turn2.type, ChatResponseType.proposal);
        expect(turn2.proposal!.itemId, 'm4');
        expect(turn2.proposal!.total, 160);
      },
    );

    test('explains sandbox limit for unsupported Swiggy requests', () async {
      final res = await api.sendChat(
        const ChatRequestModel(
          sessionId: 's1',
          message: 'Order this on Swiggy',
          requestId: 'r_swiggy',
        ),
      );

      expect(res.type, ChatResponseType.unsupported);
      expect(res.proposal, isNull);
    });

    test(
      'cancel leaves zero confirmed orders and rejects later confirmation',
      () async {
        final chat = await api.sendChat(
          const ChatRequestModel(
            sessionId: 's_cancel',
            message: 'Find vegetarian lunch within 200 rupees',
            requestId: 'req_c1',
          ),
        );
        final proposalId = chat.proposal!.id;

        final cancelled = await api.cancelProposal(
          proposalId,
          sessionId: 's_cancel',
        );
        expect(cancelled.status, 'cancelled');

        final orders = await api.getOrders(sessionId: 's_cancel');
        expect(orders, isEmpty);

        expect(
          () => api.confirmProposal(
            proposalId,
            request: const ConfirmProposalRequestModel(
              sessionId: 's_cancel',
              idempotencyKey: 'k1',
            ),
          ),
          throwsA(isA<AppException>()),
        );
      },
    );

    test(
      'stale proposal returns 409 replacement proposal without auto-confirm',
      () async {
        final chat = await api.sendChat(
          const ChatRequestModel(
            sessionId: 's_stale',
            message: 'Find vegetarian lunch within 200 rupees',
            requestId: 'req_s1',
          ),
        );
        final staleId = chat.proposal!.id;
        expect(chat.proposal!.itemId, 'm4');

        // Simulate m4 becoming unavailable before user taps Confirm.
        await api.setItemAvailability('m4', false);

        AppException? caught;
        try {
          await api.confirmProposal(
            staleId,
            request: const ConfirmProposalRequestModel(
              sessionId: 's_stale',
              idempotencyKey: 'idem_stale',
            ),
          );
        } on AppException catch (e) {
          caught = e;
        }

        expect(caught, isNotNull);
        expect(caught!.isStaleProposal, isTrue);
        expect(caught.replacementProposal, isNotNull);
        expect(caught.replacementProposal!.itemId, 'm1'); // Veg Rice Bowl ₹180
        expect(caught.replacementProposal!.isPending, isTrue);
        expect(await api.getOrders(sessionId: 's_stale'), isEmpty);

        // Confirming the replacement creates the order.
        final confirmed = await api.confirmProposal(
          caught.replacementProposal!.id,
          request: const ConfirmProposalRequestModel(
            sessionId: 's_stale',
            idempotencyKey: 'idem_replacement',
          ),
        );
        expect(confirmed.order.itemId, 'm1');
        expect((await api.getOrders(sessionId: 's_stale')).length, 1);
      },
    );
  });

  group('OrderRepository Idempotent Confirmation & Retry', () {
    test(
      'reuses exact persisted idempotencyKey when network response is lost',
      () async {
        final storage = StorageService.inMemory();
        final flakyApi = _FlakyConfirmApi(
          MockApiService(storage: storage, simulatedLatency: Duration.zero),
        );
        final repo = OrderRepository(
          apiService: flakyApi,
          storageService: storage,
        );

        final chat = await flakyApi.sendChat(
          ChatRequestModel(
            sessionId: repo.sessionId,
            message: 'Find vegetarian lunch within 200 rupees',
            requestId: 'req_flaky',
          ),
        );
        final proposalId = chat.proposal!.id;
        await repo.setActiveProposalId(proposalId);

        // First attempt saves on server, then throws timeout before client receives reply.
        await expectLater(
          () => repo.confirmProposal(proposalId),
          throwsA(
            isA<AppException>().having((e) => e.retryable, 'retryable', isTrue),
          ),
        );

        // Retry must reuse the exact same idempotencyKey and return the single saved order.
        final retryResult = await repo.confirmProposal(proposalId);
        expect(retryResult.alreadyConfirmed, isTrue);
        expect(flakyApi.recordedKeys.length, 2);
        expect(flakyApi.recordedKeys[0], flakyApi.recordedKeys[1]);
        expect((await repo.fetchOrders()).length, 1);
        expect(storage.getPendingConfirmation(), isNull);
      },
    );
  });

  group('MapsService Handoff & Validation', () {
    test('rejects invalid coordinates safely', () async {
      final service = MapsService(urlLauncher: (_) async => true);
      final res = await service.openDirections(
        latitude: 200.0,
        longitude: 76.96,
        restaurantName: 'Lunch Box',
      );
      expect(res.outcome, MapsHandoffOutcome.couldNotOpen);
    });

    test(
      'distinguishes native maps opened vs browser fallback vs failed',
      () async {
        final nativeOk = MapsService(
          urlLauncher: (uri) async => uri.scheme == 'geo',
        );
        final r1 = await nativeOk.openDirections(
          latitude: 11.02,
          longitude: 76.96,
          restaurantName: 'Lunch Box',
        );
        expect(r1.outcome, MapsHandoffOutcome.mapsOpened);

        final fallbackOnly = MapsService(
          urlLauncher: (uri) async => uri.scheme == 'https',
        );
        final r2 = await fallbackOnly.openDirections(
          latitude: 11.02,
          longitude: 76.96,
          restaurantName: 'Lunch Box',
        );
        expect(r2.outcome, MapsHandoffOutcome.browserFallbackOpened);

        final noneAvailable = MapsService(urlLauncher: (_) async => false);
        final r3 = await noneAvailable.openDirections(
          latitude: 11.02,
          longitude: 76.96,
          restaurantName: 'Lunch Box',
        );
        expect(r3.outcome, MapsHandoffOutcome.couldNotOpen);
      },
    );
  });
}

/// Simulates a lost confirmation response where the first confirm reaches the
/// server and saves the order, then fails with a retryable network timeout.
class _FlakyConfirmApi implements ApiService {
  _FlakyConfirmApi(this.inner);

  final MockApiService inner;
  final List<String> recordedKeys = [];
  bool _dropNextResponse = true;

  @override
  Future<ConfirmProposalResponseModel> confirmProposal(
    String proposalId, {
    required ConfirmProposalRequestModel request,
  }) async {
    recordedKeys.add(request.idempotencyKey);
    final res = await inner.confirmProposal(proposalId, request: request);
    if (_dropNextResponse) {
      _dropNextResponse = false;
      throw const AppException(
        code: 'NETWORK_TIMEOUT',
        message: 'Simulated lost confirmation response.',
        retryable: true,
      );
    }
    return res;
  }

  @override
  Future<CancelProposalResponseModel> cancelProposal(
    String proposalId, {
    required String sessionId,
  }) => inner.cancelProposal(proposalId, sessionId: sessionId);

  @override
  Future<HealthResponseModel> checkHealth() => inner.checkHealth();

  @override
  Future<OrderModel?> getLastOrder({required String sessionId}) =>
      inner.getLastOrder(sessionId: sessionId);

  @override
  Future<List<OrderModel>> getOrders({required String sessionId}) =>
      inner.getOrders(sessionId: sessionId);

  @override
  Future<ProposalModel> getProposal(
    String proposalId, {
    required String sessionId,
  }) => inner.getProposal(proposalId, sessionId: sessionId);

  @override
  Future<AgentRunModel> getRun(String runId, {required String sessionId}) =>
      inner.getRun(runId, sessionId: sessionId);

  @override
  Future<void> reportDeviceAction(
    String runId, {
    required DeviceActionReportRequest request,
  }) => inner.reportDeviceAction(runId, request: request);

  @override
  Future<ChatResponseModel> sendChat(ChatRequestModel request) =>
      inner.sendChat(request);
}
