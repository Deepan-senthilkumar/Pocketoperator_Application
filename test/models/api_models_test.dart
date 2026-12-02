import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_operator/core/errors/app_exception.dart';
import 'package:pocket_operator/data/models/agent_run_model.dart';
import 'package:pocket_operator/data/models/api_response.dart';
import 'package:pocket_operator/data/models/chat_response_model.dart';
import 'package:pocket_operator/data/models/confirm_proposal_response_model.dart';
import 'package:pocket_operator/data/models/device_action_model.dart';
import 'package:pocket_operator/data/models/health_response_model.dart';
import 'package:pocket_operator/data/models/order_model.dart';
import 'package:pocket_operator/data/models/proposal_model.dart';

void main() {
  group('API Model Parsing', () {
    test('parses ChatResponseModel with proposal payload', () {
      final raw = {
        'success': true,
        'data': {
          'sessionId': 'sess_123',
          'runId': 'run_abc',
          'type': 'proposal',
          'message': 'I found an available vegetarian meal.',
          'proposal': {
            'id': 'prop_1',
            'itemId': 'm4',
            'itemName': 'Veg Lunch Box',
            'restaurantId': 'r2',
            'restaurantName': 'Lunch Box (fictional)',
            'vegetarian': true,
            'quantity': 1,
            'unitPrice': 160,
            'total': 160,
            'currency': 'INR',
            'status': 'pending',
            'sandbox': true,
            'directionsRequested': false,
            'latitude': 11.02,
            'longitude': 76.96,
          },
        },
      };

      final chat = ApiResponse.unwrap(
        raw,
        (data) => ChatResponseModel.fromJson(data as Map<String, dynamic>),
      );

      expect(chat.sessionId, 'sess_123');
      expect(chat.runId, 'run_abc');
      expect(chat.type, ChatResponseType.proposal);
      expect(chat.proposal, isNotNull);
      expect(chat.proposal!.itemId, 'm4');
      expect(chat.proposal!.formattedTotal, '₹160');
      expect(chat.proposal!.hasValidCoordinates, isTrue);
      expect(chat.proposal!.isPending, isTrue);
    });

    test('parses STALE_PROPOSAL 409 error with replacementProposal', () {
      final raw = {
        'success': false,
        'error': {
          'code': 'STALE_PROPOSAL',
          'message': 'Veg Lunch Box became unavailable.',
          'retryable': false,
          'details': {
            'reason': 'availability_changed',
            'replacementProposal': {
              'id': 'prop_2',
              'itemId': 'm1',
              'itemName': 'Veg Rice Bowl',
              'restaurantId': 'r1',
              'restaurantName': 'Green Bowl (fictional)',
              'vegetarian': true,
              'quantity': 1,
              'unitPrice': 180,
              'total': 180,
              'currency': 'INR',
              'status': 'pending',
              'sandbox': true,
              'directionsRequested': true,
              'latitude': 11.01,
              'longitude': 76.95,
            },
          },
        },
      };

      expect(
        () => ApiResponse.unwrap(raw, (_) => null, statusCode: 409),
        throwsA(
          isA<AppException>()
              .having((e) => e.isStaleProposal, 'isStaleProposal', isTrue)
              .having((e) => e.code, 'code', 'STALE_PROPOSAL')
              .having(
                (e) => e.replacementProposal?.itemId,
                'replacement itemId',
                'm1',
              )
              .having(
                (e) => e.replacementProposal?.directionsRequested,
                'replacement directionsRequested',
                isTrue,
              ),
        ),
      );
    });

    test('parses ConfirmProposalResponseModel and OrderModel', () {
      final raw = {
        'runId': 'run_1',
        'proposalId': 'prop_1',
        'alreadyConfirmed': false,
        'order': {
          'id': 'ord_1',
          'proposalId': 'prop_1',
          'sessionId': 'sess_1',
          'runId': 'run_1',
          'itemId': 'm4',
          'itemName': 'Veg Lunch Box',
          'restaurantId': 'r2',
          'restaurantName': 'Lunch Box (fictional)',
          'vegetarian': true,
          'quantity': 1,
          'unitPrice': 160,
          'total': 160,
          'currency': 'INR',
          'status': 'sandbox_confirmed',
          'sandbox': true,
          'latitude': 11.02,
          'longitude': 76.96,
          'createdAt': '2026-11-30T17:10:00.000Z',
        },
        'directionsAction': {
          'allowed': true,
          'type': 'open_directions',
          'orderId': 'ord_1',
          'restaurantId': 'r2',
          'restaurantName': 'Lunch Box (fictional)',
          'latitude': 11.02,
          'longitude': 76.96,
        },
      };

      final confirm = ConfirmProposalResponseModel.fromJson(raw);
      expect(confirm.order.id, 'ord_1');
      expect(confirm.order.formattedStatus, 'Sandbox Confirmed');
      expect(confirm.order.quantity, 1);
      expect(confirm.directionsAction?.allowed, isTrue);
      expect(confirm.directionsAction?.hasValidCoordinates, isTrue);
    });

    test('parses AgentRunModel with steps and validated inputs', () {
      final run = AgentRunModel.fromJson({
        'id': 'run_99',
        'sessionId': 'sess_1',
        'status': 'completed',
        'userMessage': 'Find veg meal under 200',
        'summary': 'Proposed and saved Veg Lunch Box.',
        'createdAt': '2026-11-30T17:00:00.000Z',
        'updatedAt': '2026-11-30T17:01:00.000Z',
        'steps': [
          {
            'stepNumber': 1,
            'title': 'search_menu executed',
            'toolName': 'search_menu',
            'validatedInputs': {'vegetarian': true, 'maxBudget': 200},
            'outcome': 'match_found',
            'summary': 'Found Veg Lunch Box (m4) at ₹160.',
            'timestamp': '2026-11-30T17:00:05.000Z',
          },
        ],
      });

      expect(run.id, 'run_99');
      expect(run.steps.length, 1);
      expect(run.steps.first.toolName, 'search_menu');
      expect(run.steps.first.validatedInputs?['maxBudget'], 200);
    });

    test('rejects invalid proposal coordinate bounds cleanly', () {
      final badProposal = ProposalModel.fromJson({
        'id': 'prop_bad',
        'itemId': 'm1',
        'itemName': 'Veg Rice Bowl',
        'restaurantId': 'r1',
        'restaurantName': 'Green Bowl (fictional)',
        'vegetarian': true,
        'quantity': 1,
        'unitPrice': 180,
        'total': 180,
        'currency': 'INR',
        'status': 'pending',
        'sandbox': true,
        'directionsRequested': false,
        'latitude': 125.0,
        'longitude': 76.95,
      });

      expect(badProposal.hasValidCoordinates, isFalse);
    });

    test('throws typed AppException on missing required fields', () {
      expect(
        () => OrderModel.fromJson({'itemName': 'Incomplete'}),
        throwsA(
          isA<AppException>().having((e) => e.code, 'code', 'INVALID_RESPONSE'),
        ),
      );
    });

    test('parses Node.js backend health, chat deviceAction, confirm, and trace schemas', () {
      final health = HealthResponseModel.fromJson({
        'status': 'ok',
        'sandbox': true,
        'database': {
          'connected': true,
          'state': 'connected',
          'transactionsSupported': true,
        },
        'llm': {
          'provider': 'gemini',
          'model': 'gemini-2.5-flash',
          'isMock': false,
        },
      });
      expect(health.isHealthy, isTrue);
      expect(health.database, 'connected');
      expect(health.llmConfigured, isTrue);
      expect(health.mode, 'gemini');

      final chat = ChatResponseModel.fromJson({
        'sessionId': 'sess_1',
        'runId': 'run_1',
        'type': 'directions',
        'message': 'Directions are ready.',
        'deviceAction': {
          'type': 'open_directions',
          'orderId': 'ord_1',
          'restaurantName': 'Lunch Box (fictional)',
          'latitude': 11.02,
          'longitude': 76.96,
        },
      });
      expect(chat.directionsAction, isNotNull);
      expect(chat.directionsAction!.allowed, isTrue);
      expect(chat.directionsAction!.orderId, 'ord_1');

      final confirmNoAuto = ConfirmProposalResponseModel.fromJson({
        'idempotentReplay': true,
        'autoLaunchDirections': false,
        'order': {
          'id': 'ord_1',
          'proposalId': 'prop_1',
          'sessionId': 'sess_1',
          'runId': 'run_1',
          'itemId': 'm4',
          'itemName': 'Veg Lunch Box',
          'restaurantId': 'r2',
          'restaurantName': 'Lunch Box (fictional)',
          'vegetarian': true,
          'quantity': 1,
          'unitPrice': 160,
          'total': 160,
          'currency': 'INR',
          'status': 'sandbox_order_saved',
          'sandbox': true,
          'latitude': 11.02,
          'longitude': 76.96,
          'createdAt': '2026-11-30T17:10:00.000Z',
        },
        'deviceAction': {
          'type': 'open_directions',
          'orderId': 'ord_1',
          'restaurantName': 'Lunch Box (fictional)',
          'latitude': 11.02,
          'longitude': 76.96,
        },
      });
      expect(confirmNoAuto.alreadyConfirmed, isTrue);
      expect(confirmNoAuto.order.formattedStatus, 'Sandbox Confirmed');
      expect(confirmNoAuto.directionsAction?.allowed, isFalse);

      final traceRun = AgentRunModel.fromJson({
        'runId': 'run_trace_1',
        'sessionId': 'sess_1',
        'userMessage': 'Find cheapest veg meal',
        'status': 'awaiting_approval',
        'decisionSummary': 'Prepared pending proposal prop_1.',
        'startedAt': '2026-11-30T17:00:00.000Z',
        'completedAt': '2026-11-30T17:00:02.000Z',
        'stateTransitions': [
          {
            'from': null,
            'to': 'received',
            'reason': 'Request received by orchestrator',
            'at': '2026-11-30T17:00:00.000Z',
          },
          {
            'from': 'preparing_proposal',
            'to': 'awaiting_approval',
            'reason': 'Prepared pending proposal prop_1.',
            'at': '2026-11-30T17:00:02.000Z',
          },
        ],
        'toolLogs': [
          {
            'sequence': 1,
            'toolName': 'search_menu',
            'validatedArgs': {
              'dietaryPreference': 'vegetarian',
              'maximumBudget': 200,
            },
            'sanitizedOutcome': {
              'items': [
                {'itemId': 'm4'},
              ],
            },
            'status': 'ok',
            'durationMs': 15,
            'createdAt': '2026-11-30T17:00:01.000Z',
          },
        ],
        'deviceActions': [
          {
            'actionType': 'open_directions',
            'orderId': 'ord_1',
            'outcome': 'maps_opened',
            'details': 'Maps opened for Lunch Box',
            'reportedAt': '2026-11-30T17:00:05.000Z',
          },
        ],
      });
      expect(traceRun.id, 'run_trace_1');
      expect(traceRun.summary, 'Prepared pending proposal prop_1.');
      expect(traceRun.steps.length, 4);
      expect(traceRun.steps[1].toolName, 'search_menu');
      expect(traceRun.steps[3].toolName, 'open_directions');

      final actionReport = DeviceActionReportRequest(
        sessionId: 'sess_1',
        action: 'open_directions',
        outcome: MapsHandoffOutcome.couldNotOpen.apiValue,
        message: 'Could not open directions on this device.',
        timestamp: DateTime.utc(2026, 11, 30, 17, 10),
        orderId: 'ord_1',
        restaurantId: 'r2',
        latitude: 11.02,
        longitude: 76.96,
      );
      final backendPayload = actionReport.toBackendJson();
      expect(backendPayload['actionType'], 'open_directions');
      expect(backendPayload['outcome'], 'directions_failed');
      expect(backendPayload['orderId'], 'ord_1');
      expect(backendPayload.containsKey('action'), isFalse);
      expect(backendPayload.containsKey('restaurantId'), isFalse);
    });
  });
}
