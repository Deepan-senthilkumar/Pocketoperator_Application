import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:pocket_operator/app/routes/app_pages.dart';
import 'package:pocket_operator/app/routes/app_routes.dart';
import 'package:pocket_operator/app/theme/app_theme.dart';
import 'package:pocket_operator/core/errors/app_exception.dart';
import 'package:pocket_operator/core/services/maps_service.dart';
import 'package:pocket_operator/core/services/speech_service.dart';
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
import 'package:pocket_operator/features/assistant/widgets/pocket_operator_header.dart';
import 'package:pocket_operator/data/repositories/assistant_repository.dart';
import 'package:pocket_operator/data/repositories/order_repository.dart';
import 'package:pocket_operator/data/services/api_service.dart';
import 'package:pocket_operator/data/services/mock_api_service.dart';
import 'package:pocket_operator/features/assistant/controllers/assistant_controller.dart';

void main() {
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  Widget buildTestApp({
    required ApiService apiService,
    required StorageService storageService,
    MapsService? mapsService,
  }) {
    Get.put<StorageService>(storageService, permanent: true);
    Get.put<ApiService>(apiService, permanent: true);
    Get.put<MapsService>(
      mapsService ?? MapsService(urlLauncher: (_) async => true),
      permanent: true,
    );
    Get.put<SpeechService>(SpeechService(), permanent: true);
    Get.put<AssistantRepository>(
      AssistantRepository(
        apiService: apiService,
        storageService: storageService,
      ),
      permanent: true,
    );
    Get.put<OrderRepository>(
      OrderRepository(apiService: apiService, storageService: storageService),
      permanent: true,
    );

    return GetMaterialApp(
      key: UniqueKey(),
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.assistant,
      getPages: AppPages.pages,
    );
  }

  testWidgets(
    'Assistant screen renders mock indicator, prompts, and proposals',
    (tester) async {
      final storage = StorageService.inMemory();
      final api = MockApiService(
        storage: storage,
        simulatedLatency: Duration.zero,
      );

      await tester.pumpWidget(
        buildTestApp(apiService: api, storageService: storage),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(PocketOperatorHeader),
          matching: find.text('Pocket Operator'),
        ),
        findsOneWidget,
      );
      expect(find.text('AI-Powered Meal Assistant'), findsOneWidget);
      expect(find.byKey(const Key('push_to_talk_button')), findsOneWidget);
      expect(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
        findsOneWidget,
      );

      // Submitting a suggested prompt runs through the backend and displays a proposal card.
      await tester.tap(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Veg Lunch Box'), findsWidgets);
      expect(find.text('Review & Confirm'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Order review enforces explicit approval, handles stale replacement, and saves order',
    (tester) async {
      final storage = StorageService.inMemory();
      final mockApi = MockApiService(
        storage: storage,
        simulatedLatency: Duration.zero,
      );
      await tester.pumpWidget(
        buildTestApp(apiService: mockApi, storageService: storage),
      );
      await tester.pumpAndSettle();

      // Ask for cheapest veg meal <= 200.
      await tester.enterText(
        find.byType(TextField),
        'Find cheapest vegetarian lunch under 200 rupees',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('send_message_button')));
      await tester.pumpAndSettle();

      // Open Order Review screen.
      await tester.ensureVisible(find.text('Review & Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review & Confirm'));
      await tester.pumpAndSettle();

      expect(find.text('Veg Lunch Box'), findsOneWidget);
      expect(find.text('Lunch Box (fictional)'), findsOneWidget);
      expect(find.byKey(const Key('confirm_proposal_button')), findsOneWidget);

      // Simulate item availability change before tapping Confirm.
      await mockApi.setItemAvailability('m4', false);
      await tester.tap(find.byKey(const Key('confirm_proposal_button')));
      await tester.pumpAndSettle();

      // Must NOT auto-confirm replacement; shows warning & updated proposal for m1.
      expect(
        find.text('Price or Availability Changed — Fresh Approval Required'),
        findsOneWidget,
      );
      expect(find.text('Veg Rice Bowl'), findsOneWidget);
      expect(find.text('Confirm Updated Proposal'), findsOneWidget);

      // Explicitly confirm replacement proposal.
      await tester.ensureVisible(find.text('Confirm Updated Proposal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Updated Proposal'));
      await tester.pumpAndSettle();

      expect(find.text('Sandbox Order Saved'), findsOneWidget);
      expect(find.text('Veg Rice Bowl'), findsWidgets);
      expect(
        find.byKey(const Key('success_open_directions_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('success_view_history_button')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Order review shows retry state on network error during confirm',
    (tester) async {
      final storage = StorageService.inMemory();
      final baseMock = MockApiService(
        storage: storage,
        simulatedLatency: Duration.zero,
      );
      final failingOnceApi = _FailingOnceConfirmApi(baseMock);

      await tester.pumpWidget(
        buildTestApp(apiService: failingOnceApi, storageService: storage),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Review & Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review & Confirm'));
      await tester.pumpAndSettle();

      // First confirm fails with timeout -> displays Retry Confirmation.
      await tester.ensureVisible(
        find.byKey(const Key('confirm_proposal_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_proposal_button')));
      await tester.pumpAndSettle();

      expect(find.text('Retry Confirmation'), findsOneWidget);

      // Retrying succeeds with the same idempotencyKey.
      await tester.ensureVisible(find.text('Retry Confirmation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry Confirmation'));
      await tester.pumpAndSettle();

      expect(find.text('Sandbox Order Saved'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Order History and Agent Activity screens render saved order and trace',
    (tester) async {
      final storage = StorageService.inMemory();
      final api = MockApiService(
        storage: storage,
        simulatedLatency: Duration.zero,
      );

      await tester.pumpWidget(
        buildTestApp(apiService: api, storageService: storage),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Review & Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review & Confirm'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('confirm_proposal_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_proposal_button')));
      await tester.pumpAndSettle();

      expect(find.text('Sandbox Order Saved'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('success_view_history_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('success_view_history_button')));
      await tester.pumpAndSettle();

      expect(find.text('Order History'), findsOneWidget);
      expect(find.text('Veg Lunch Box'), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);

      await tester.tap(find.byTooltip('View agent activity'));
      await tester.pumpAndSettle();

      expect(find.text('Agent Activity'), findsOneWidget);
      expect(find.text('Observable Execution Steps'), findsOneWidget);
      expect(find.text('User request received'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('search_menu'), 250);
      expect(find.text('search_menu'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('prepare_order'), 250);
      expect(find.text('prepare_order'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('confirm_order'), 250);
      expect(find.text('confirm_order'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Chat history persists locally and hides resolved proposal actions on restart',
    (tester) async {
      final storage = StorageService.inMemory();
      final api = MockApiService(
        storage: storage,
        simulatedLatency: Duration.zero,
      );

      await tester.pumpWidget(
        buildTestApp(apiService: api, storageService: storage),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Veg Lunch Box'), findsOneWidget);
      expect(find.text('Review & Confirm'), findsOneWidget);

      // Simulate closing and reopening the app with the same local storage.
      Get.reset();
      await tester.pumpWidget(
        buildTestApp(apiService: api, storageService: storage),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
        findsNWidgets(2), // 1 in suggested prompts + 1 restored user bubble
      );
      expect(find.text('Review & Confirm'), findsOneWidget);

      // Cancel the proposal, then simulate another app restart.
      final propId = storage.getActiveProposalId()!;
      await api.cancelProposal(propId, sessionId: storage.getOrCreateSessionId());
      Get.reset();
      await tester.pumpWidget(
        buildTestApp(apiService: api, storageService: storage),
      );
      await tester.pumpAndSettle();

      expect(find.text('Review & Confirm'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Lifecycle pause stops active recording and resume preserves pending proposal',
    (tester) async {
      final storage = StorageService.inMemory();
      final api = MockApiService(
        storage: storage,
        simulatedLatency: Duration.zero,
      );

      await tester.pumpWidget(
        buildTestApp(apiService: api, storageService: storage),
      );
      await tester.pumpAndSettle();

      Future<void> moveToBackground() async {
        for (final state in const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pump();
        }
      }

      Future<void> resumeToForeground() async {
        for (final state in const [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pump();
        }
      }

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      final assistantCtrl = Get.find<AssistantController>();
      assistantCtrl.isRecording.value = true;
      assistantCtrl.recordingSeconds.value = 7;

      // Simulate pressing Home (resumed -> inactive -> hidden -> paused), then resume.
      await moveToBackground();
      await tester.pumpAndSettle();

      expect(assistantCtrl.isRecording.value, isFalse);
      expect(assistantCtrl.recordingSeconds.value, 0);

      await resumeToForeground();
      await tester.pumpAndSettle();

      // Scenario B: Prepare a pending Veg Lunch Box proposal (₹160), then background and resume.
      await tester.tap(
        find.text('Find the cheapest vegetarian lunch within 200 rupees.'),
      );
      await tester.pumpAndSettle();
      expect(assistantCtrl.activeProposal.value?.itemName, 'Veg Lunch Box');
      expect(find.text('Veg Lunch Box'), findsOneWidget);

      await moveToBackground();
      await resumeToForeground();
      await tester.pumpAndSettle();

      // Pending proposal stays preserved with zero auto-confirmed orders.
      final orders = await api.getOrders(
        sessionId: storage.getOrCreateSessionId(),
      );
      expect(orders, isEmpty);
      expect(assistantCtrl.activeProposal.value?.itemName, 'Veg Lunch Box');
      expect(assistantCtrl.activeProposal.value?.total, 160);

      await tester.ensureVisible(find.text('Review & Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review & Confirm'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('confirm_proposal_button')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _FailingOnceConfirmApi implements ApiService {
  _FailingOnceConfirmApi(this.inner);

  final MockApiService inner;
  bool _shouldFail = true;

  @override
  Future<ConfirmProposalResponseModel> confirmProposal(
    String proposalId, {
    required ConfirmProposalRequestModel request,
  }) async {
    if (_shouldFail) {
      _shouldFail = false;
      throw const AppException(
        code: 'NETWORK_TIMEOUT',
        message: 'Connection timed out while confirming proposal.',
        retryable: true,
      );
    }
    return inner.confirmProposal(proposalId, request: request);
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
