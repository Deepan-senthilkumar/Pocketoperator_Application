import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_operator/core/errors/app_exception.dart';
import 'package:pocket_operator/core/network/dio_client.dart';
import 'package:pocket_operator/core/services/storage_service.dart';
import 'package:pocket_operator/data/models/chat_request_model.dart';
import 'package:pocket_operator/data/models/chat_response_model.dart';
import 'package:pocket_operator/data/models/confirm_proposal_request_model.dart';
import 'package:pocket_operator/data/models/device_action_model.dart';
import 'package:pocket_operator/data/repositories/assistant_repository.dart';
import 'package:pocket_operator/data/repositories/order_repository.dart';
import 'package:pocket_operator/data/services/real_api_service.dart';

void main() {
  group('RealApiService full backend contract', () {
    test('integrates all endpoints, X-Session-Id headers, and error codes with Node.js backend shapes', () async {
      final recorded = <_RecordedRequest>[];
      final dio = Dio(
        BaseOptions(
          baseUrl: 'http://localhost:3000',
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      var returnNullLastOrder = true;
      var confirmMode = 'success';

      dio.httpClientAdapter = _FakeAdapter((options, body) {
        recorded.add(
          _RecordedRequest(
            method: options.method,
            path: options.path,
            headers: Map<String, dynamic>.from(options.headers),
            body: body,
            receiveTimeout: options.receiveTimeout,
          ),
        );

        if (options.path == '/api/health') {
          return _FakeResponse(200, {
            'success': true,
            'data': {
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
            },
          });
        }

        if (options.path == '/api/agent/chat') {
          final msg = body?['message']?.toString() ?? '';
          if (msg.contains('directions')) {
            return _FakeResponse(200, {
              'success': true,
              'data': {
                'sessionId': 'sess_1',
                'runId': 'run_dir',
                'requestId': 'req_dir',
                'type': 'directions',
                'message': 'Maps directions are ready for Lunch Box.',
                'deviceAction': {
                  'type': 'open_directions',
                  'orderId': 'ord_1',
                  'restaurantName': 'Lunch Box (fictional)',
                  'latitude': 11.02,
                  'longitude': 76.96,
                },
              },
            });
          }
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'sessionId': 'sess_1',
              'runId': 'run_1',
              'requestId': 'req_1',
              'type': 'proposal',
              'message': 'Prepared pending proposal.',
              'proposal': {
                'id': 'prop_1',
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
                'status': 'pending',
                'sandbox': true,
                'directionsRequested': true,
                'latitude': 11.02,
                'longitude': 76.96,
              },
            },
          });
        }

        if (options.path == '/api/proposals/prop_1') {
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'proposal': {
                'id': 'prop_1',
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
                'status': 'pending',
                'sandbox': true,
                'directionsRequested': true,
                'latitude': 11.02,
                'longitude': 76.96,
              },
            },
          });
        }

        if (options.path == '/api/proposals/prop_missing') {
          return _FakeResponse(404, {
            'success': false,
            'error': {
              'code': 'PROPOSAL_NOT_FOUND',
              'message': 'Proposal "prop_missing" was not found.',
              'retryable': false,
              'details': {},
            },
          });
        }

        if (options.path == '/api/proposals/prop_1/confirm') {
          if (confirmMode == 'not_pending') {
            return _FakeResponse(409, {
              'success': false,
              'error': {
                'code': 'PROPOSAL_NOT_PENDING',
                'message': 'Proposal is already cancelled.',
                'retryable': false,
                'details': {'status': 'cancelled'},
              },
            });
          }
          if (confirmMode == 'stale') {
            return _FakeResponse(409, {
              'success': false,
              'error': {
                'code': 'STALE_PROPOSAL',
                'message': 'Veg Lunch Box became unavailable.',
                'retryable': false,
                'details': {
                  'staleReason': 'Veg Lunch Box became unavailable.',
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
            });
          }
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'idempotentReplay': confirmMode == 'replay',
              'autoLaunchDirections': true,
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
                'sandbox': true,
                'status': 'sandbox_order_saved',
                'latitude': 11.02,
                'longitude': 76.96,
                'createdAt': '2026-11-30T17:01:00.000Z',
              },
              'deviceAction': {
                'type': 'open_directions',
                'orderId': 'ord_1',
                'restaurantName': 'Lunch Box (fictional)',
                'latitude': 11.02,
                'longitude': 76.96,
              },
            },
          });
        }

        if (options.path == '/api/proposals/prop_1/cancel') {
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'proposal': {
                'id': 'prop_1',
                'status': 'cancelled',
                'runId': 'run_1',
              },
            },
          });
        }

        if (options.path == '/api/orders') {
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'sessionId': 'sess_1',
              'orders': [
                {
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
                  'sandbox': true,
                  'status': 'sandbox_order_saved',
                  'latitude': 11.02,
                  'longitude': 76.96,
                  'createdAt': '2026-11-30T17:01:00.000Z',
                },
              ],
            },
          });
        }

        if (options.path == '/api/orders/last') {
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'sessionId': 'sess_1',
              'order': returnNullLastOrder
                  ? null
                  : {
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
                      'sandbox': true,
                      'status': 'sandbox_order_saved',
                      'latitude': 11.02,
                      'longitude': 76.96,
                      'createdAt': '2026-11-30T17:01:00.000Z',
                    },
            },
          });
        }

        if (options.path == '/api/runs/run_1') {
          return _FakeResponse(200, {
            'success': true,
            'data': {
              'trace': {
                'runId': 'run_1',
                'sessionId': 'sess_1',
                'status': 'completed',
                'decisionSummary': 'Done.',
                'startedAt': '2026-11-30T17:00:00.000Z',
                'completedAt': '2026-11-30T17:00:01.000Z',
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
                    'status': 'success',
                    'durationMs': 12,
                    'createdAt': '2026-11-30T17:00:00.500Z',
                  },
                ],
                'stateTransitions': const [],
                'deviceActions': const [],
              },
            },
          });
        }

        return _FakeResponse(200, {'success': true, 'data': {}});
      });

      final service = RealApiService(client: DioClient(dio: dio));

      // 1. Health
      final health = await service.checkHealth();
      expect(health.isHealthy, isTrue);
      expect(health.llmConfigured, isTrue);
      expect(health.mode, 'gemini');

      // 2. Chat (proposal & directions + >= 65s timeout)
      final chatProp = await service.sendChat(
        const ChatRequestModel(
          sessionId: 'sess_1',
          message: 'Find veg meal within 200',
          requestId: 'req_1',
        ),
      );
      expect(chatProp.type, ChatResponseType.proposal);
      expect(chatProp.proposal?.id, 'prop_1');
      expect(recorded.last.receiveTimeout!.inSeconds, greaterThanOrEqualTo(65));

      final chatDir = await service.sendChat(
        const ChatRequestModel(
          sessionId: 'sess_1',
          message: 'Open directions for my last order',
          requestId: 'req_dir',
        ),
      );
      expect(chatDir.type, ChatResponseType.directions);
      expect(chatDir.directionsAction?.allowed, isTrue);
      expect(chatDir.directionsAction?.orderId, 'ord_1');

      // 3. Get proposal
      final prop = await service.getProposal('prop_1', sessionId: 'sess_1');
      expect(prop.id, 'prop_1');
      expect(recorded.last.headers['X-Session-Id'], 'sess_1');

      // 4. Confirm (success, replay, 409 STALE_PROPOSAL, 409 PROPOSAL_NOT_PENDING)
      final confirmed = await service.confirmProposal(
        'prop_1',
        request: const ConfirmProposalRequestModel(
          sessionId: 'sess_1',
          idempotencyKey: 'idem_1',
        ),
      );
      expect(confirmed.alreadyConfirmed, isFalse);
      expect(confirmed.order.formattedStatus, 'Sandbox Confirmed');
      expect(confirmed.directionsAction?.allowed, isTrue);

      confirmMode = 'replay';
      final replayed = await service.confirmProposal(
        'prop_1',
        request: const ConfirmProposalRequestModel(
          sessionId: 'sess_1',
          idempotencyKey: 'idem_1',
        ),
      );
      expect(replayed.alreadyConfirmed, isTrue);

      confirmMode = 'stale';
      await expectLater(
        () => service.confirmProposal(
          'prop_1',
          request: const ConfirmProposalRequestModel(
            sessionId: 'sess_1',
            idempotencyKey: 'idem_2',
          ),
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.isStaleProposal, 'isStaleProposal', isTrue)
              .having(
                (e) => e.replacementProposal?.id,
                'replacementProposal.id',
                'prop_2',
              ),
        ),
      );

      confirmMode = 'not_pending';
      await expectLater(
        () => service.confirmProposal(
          'prop_1',
          request: const ConfirmProposalRequestModel(
            sessionId: 'sess_1',
            idempotencyKey: 'idem_3',
          ),
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.code, 'code', 'PROPOSAL_NOT_PENDING')
              .having((e) => e.isStaleProposal, 'isStaleProposal', isFalse),
        ),
      );

      // 5. Cancel proposal
      final cancelled = await service.cancelProposal(
        'prop_1',
        sessionId: 'sess_1',
      );
      expect(cancelled.proposalId, 'prop_1');
      expect(cancelled.status, 'cancelled');
      expect(cancelled.runId, 'run_1');

      // 6. Orders & Last order (null + non-null)
      final orders = await service.getOrders(sessionId: 'sess_1');
      expect(orders.length, 1);
      expect(orders.first.formattedStatus, 'Sandbox Confirmed');
      expect(recorded.last.headers['X-Session-Id'], 'sess_1');

      expect(await service.getLastOrder(sessionId: 'sess_1'), isNull);
      returnNullLastOrder = false;
      final lastOrder = await service.getLastOrder(sessionId: 'sess_1');
      expect(lastOrder?.id, 'ord_1');

      // 7. Run trace
      final run = await service.getRun('run_1', sessionId: 'sess_1');
      expect(run.id, 'run_1');
      expect(run.summary, 'Done.');
      expect(run.steps.length, 1);
      expect(run.steps.first.toolName, 'search_menu');
      expect(recorded.last.headers['X-Session-Id'], 'sess_1');

      // 8. Report device action (maps_opened & failed -> directions_failed)
      await service.reportDeviceAction(
        'run_1',
        request: DeviceActionReportRequest(
          sessionId: 'sess_1',
          action: 'open_directions',
          outcome: MapsHandoffOutcome.couldNotOpen.apiValue,
          message: 'Could not open Maps',
          timestamp: DateTime.utc(2026, 11, 30),
          orderId: 'ord_1',
        ),
      );
      expect(recorded.last.path, '/api/runs/run_1/device-actions');
      expect(recorded.last.body?['actionType'], 'open_directions');
      expect(recorded.last.body?['outcome'], 'directions_failed');
      expect(recorded.last.body?['orderId'], 'ord_1');
      expect(recorded.last.body?['details'], 'Could not open Maps');

      // 9. Repository cleanup on 404/409 terminal proposal errors
      final storage = StorageService.inMemory();
      await storage.setActiveProposalId('prop_missing');
      final assistantRepo = AssistantRepository(
        apiService: service,
        storageService: storage,
      );
      expect(await assistantRepo.restorePendingProposal(), isNull);
      expect(storage.getActiveProposalId(), isNull);

      await storage.setActiveProposalId('prop_1');
      final orderRepo = OrderRepository(
        apiService: service,
        storageService: storage,
      );
      await expectLater(
        () => orderRepo.confirmProposal('prop_1'),
        throwsA(isA<AppException>()),
      );
      expect(storage.getActiveProposalId(), isNull);
      expect(storage.getPendingConfirmation(), isNull);
    });
  });
}

class _RecordedRequest {
  _RecordedRequest({
    required this.method,
    required this.path,
    required this.headers,
    this.body,
    this.receiveTimeout,
  });

  final String method;
  final String path;
  final Map<String, dynamic> headers;
  final Map<String, dynamic>? body;
  final Duration? receiveTimeout;
}

class _FakeResponse {
  _FakeResponse(this.statusCode, this.body);
  final int statusCode;
  final Map<String, dynamic> body;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final _FakeResponse Function(
    RequestOptions options,
    Map<String, dynamic>? body,
  )
  handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Map<String, dynamic>? body;
    if (options.data is Map) {
      body = Map<String, dynamic>.from(options.data as Map);
    }
    final res = handler(options, body);
    return ResponseBody.fromString(
      jsonEncode(res.body),
      res.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
