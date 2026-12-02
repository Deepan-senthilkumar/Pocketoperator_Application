import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:uuid/uuid.dart';

import '../../core/constants/storage_keys.dart';
import '../../core/errors/app_exception.dart';
import '../../core/services/storage_service.dart';
import '../../core/utils/language_helper.dart';
import '../models/agent_run_model.dart';
import '../models/chat_request_model.dart';
import '../models/chat_response_model.dart';
import '../models/confirm_proposal_request_model.dart';
import '../models/confirm_proposal_response_model.dart';
import '../models/device_action_model.dart';
import '../models/health_response_model.dart';
import '../models/order_model.dart';
import '../models/proposal_model.dart';
import 'api_service.dart';

/// Development-only mock implementation of [ApiService] backed by `catalog.json`.
///
/// Simulates multi-turn clarification, catalog selection rules, idempotent order
/// confirmation, stale proposal detection, and observable agent traces.
/// Never presented as a real LLM integration.
class MockApiService implements ApiService {
  MockApiService({
    StorageService? storage,
    Duration? simulatedLatency,
    Uuid? uuid,
  }) : _storage = storage ?? StorageService.inMemory(),
       _simulatedLatency =
           simulatedLatency ?? const Duration(milliseconds: 350),
       _uuid = uuid ?? const Uuid() {
    _hydrateFromStorage();
  }

  final StorageService _storage;
  final Duration _simulatedLatency;
  final Uuid _uuid;

  static String? _cachedAssetJson;

  bool _catalogLoaded = false;
  late List<_MockRestaurant> _restaurants = _defaultRestaurants();
  late List<MockMenuItem> _items = _defaultItems();

  final Map<String, _SessionPreferences> _sessionPrefs = {};
  final Map<String, ProposalModel> _proposals = {};
  final Map<String, OrderModel> _orders = {};
  final Map<String, String> _idempotencyOrderIndex = {};
  final Map<String, AgentRunModel> _runs = {};
  final Map<String, ChatResponseModel> _requestCache = {};
  final Map<String, _ItemOverride> _overrides = {};

  /// Reads `assets/catalog.json` once in Flutter runtime; falls back safely to
  /// the identical embedded seed snapshot in pure unit tests.
  Future<void> _ensureCatalogLoaded() async {
    if (_catalogLoaded) return;
    _catalogLoaded = true;
    try {
      final raw =
          _cachedAssetJson ??
          await rootBundle.loadString('assets/catalog.json', cache: false);
      _cachedAssetJson = raw;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final rawRestaurants = decoded['restaurants'];
        final rawItems = decoded['items'];
        if (rawRestaurants is List && rawItems is List) {
          _restaurants = rawRestaurants
              .whereType<Map>()
              .map(
                (r) => _MockRestaurant(
                  id: r['id'].toString(),
                  name: r['name'].toString(),
                  latitude: (r['latitude'] as num).toDouble(),
                  longitude: (r['longitude'] as num).toDouble(),
                ),
              )
              .toList();
          _items = rawItems
              .whereType<Map>()
              .map(
                (i) => MockMenuItem(
                  id: i['id'].toString(),
                  restaurantId: i['restaurant_id'].toString(),
                  name: i['name'].toString(),
                  vegetarian: i['vegetarian'] == true,
                  price: i['price'] as num,
                  available: i['available'] == true,
                  description: (i['description'] ?? '').toString(),
                ),
              )
              .toList();
        }
      }
    } catch (_) {
      // Pure Dart unit tests without asset bundle keep default seed snapshot.
    }
  }

  List<MockMenuItem> get currentCatalogItems {
    return _items.map((item) {
      final ov = _overrides[item.id];
      if (ov == null) return item;
      return item.copyWith(
        available: ov.available ?? item.available,
        price: ov.price ?? item.price,
      );
    }).toList();
  }

  /// Dev-only helper to simulate changed availability during demos/tests.
  Future<void> setItemAvailability(String itemId, bool available) async {
    final existing = _overrides[itemId];
    _overrides[itemId] = _ItemOverride(
      available: available,
      price: existing?.price,
    );
    await _persistState();
  }

  Future<void> _delay() async {
    if (_simulatedLatency > Duration.zero) {
      await Future<void>.delayed(_simulatedLatency);
    }
  }

  @override
  Future<HealthResponseModel> checkHealth() async {
    await _ensureCatalogLoaded();
    await _delay();
    return HealthResponseModel(
      status: 'ok',
      database: 'mock-local-storage',
      llmConfigured: false,
      timestamp: DateTime.now().toUtc(),
      mode: 'mock',
    );
  }

  @override
  Future<ChatResponseModel> sendChat(ChatRequestModel request) async {
    await _ensureCatalogLoaded();
    await _delay();

    final cached = _requestCache[request.requestId];
    if (cached != null) {
      return cached;
    }

    final now = DateTime.now().toUtc();
    final runId = 'run_${_uuid.v4().substring(0, 8)}';
    final text = request.message.trim();
    final lower = text.toLowerCase();

    final steps = <AgentStepModel>[
      AgentStepModel(
        stepNumber: 1,
        title: 'User request received',
        outcome: 'completed',
        summary: 'Accepted user prompt in session ${request.sessionId}.',
        timestamp: now,
      ),
    ];

    if (_isUnsupportedExternalRequest(lower)) {
      steps.add(
        AgentStepModel(
          stepNumber: 2,
          title: 'Request scope checked',
          outcome: 'unsupported',
          summary: 'Detected unsupported external delivery/payment platform request.',
          timestamp: now.add(const Duration(milliseconds: 50)),
        ),
      );
      final run = AgentRunModel(
        id: runId,
        sessionId: request.sessionId,
        status: 'unsupported',
        userMessage: text,
        summary: 'Explained sandbox scope limits and offered sandbox meal pickup workflow.',
        createdAt: now,
        updatedAt: now.add(const Duration(milliseconds: 50)),
        steps: steps,
      );
      _runs[runId] = run;
      final res = ChatResponseModel(
        sessionId: request.sessionId,
        runId: runId,
        type: ChatResponseType.unsupported,
        message: 'Pocket Operator is a sandbox pickup prototype and cannot place real orders on Swiggy, Zomato, or external delivery platforms. I can search our fictional menu and prepare a sandbox pickup order instead.',
      );
      _requestCache[request.requestId] = res;
      await _persistState();
      return res;
    }

    final asksDirections = _mentionsDirections(lower);
    final asksLastOrder = _mentionsLastOrder(lower);

    // Handle "Open directions for my last order."
    if (asksDirections && asksLastOrder) {
      final lastOrder = await getLastOrder(sessionId: request.sessionId);
      steps.add(
        AgentStepModel(
          stepNumber: 2,
          title: 'get_last_order executed',
          toolName: 'get_last_order',
          validatedInputs: {'sessionId': request.sessionId},
          outcome: lastOrder != null ? 'found' : 'empty',
          summary: lastOrder != null
              ? 'Loaded last confirmed sandbox order ${lastOrder.id} (${lastOrder.restaurantName}).'
              : 'No confirmed sandbox order found in this session.',
          timestamp: now.add(const Duration(milliseconds: 60)),
        ),
      );

      if (lastOrder == null) {
        final run = AgentRunModel(
          id: runId,
          sessionId: request.sessionId,
          status: 'completed',
          userMessage: text,
          summary: 'No confirmed sandbox order exists yet for directions.',
          createdAt: now,
          updatedAt: now.add(const Duration(milliseconds: 60)),
          steps: steps,
        );
        _runs[runId] = run;
        final res = ChatResponseModel(
          sessionId: request.sessionId,
          runId: runId,
          type: ChatResponseType.message,
          message: 'You do not have a confirmed order yet. Ask me to find a meal first, confirm it, and then I can open directions.',
        );
        _requestCache[request.requestId] = res;
        await _persistState();
        return res;
      }

      steps.add(
        AgentStepModel(
          stepNumber: 3,
          title: 'open_directions prepared',
          toolName: 'open_directions',
          validatedInputs: {
            'orderId': lastOrder.id,
            'restaurantId': lastOrder.restaurantId,
            'latitude': lastOrder.latitude,
            'longitude': lastOrder.longitude,
          },
          outcome: 'handoff_ready',
          summary:
              'Prepared coordinates for ${lastOrder.restaurantName}; awaiting mobile Maps handoff outcome.',
          timestamp: now.add(const Duration(milliseconds: 110)),
        ),
      );

      final run = AgentRunModel(
        id: runId,
        sessionId: request.sessionId,
        status: 'completed',
        userMessage: text,
        summary: 'Retrieved coordinates for last order ${lastOrder.id}.',
        createdAt: now,
        updatedAt: now.add(const Duration(milliseconds: 110)),
        steps: steps,
      );
      _runs[runId] = run;

      final res = ChatResponseModel(
        sessionId: request.sessionId,
        runId: runId,
        type: ChatResponseType.directions,
        message:
            'Opening directions for ${lastOrder.itemName} from ${lastOrder.restaurantName}.',
        order: lastOrder,
        directionsAction: DirectionsActionModel(
          allowed: true,
          type: 'open_directions',
          orderId: lastOrder.id,
          restaurantId: lastOrder.restaurantId,
          restaurantName: lastOrder.restaurantName,
          latitude: lastOrder.latitude,
          longitude: lastOrder.longitude,
        ),
      );
      _requestCache[request.requestId] = res;
      await _persistState();
      return res;
    }

    // Parse dietary preference, meal query, and budget, preserving session state across turns.
    final prior =
        _sessionPrefs[request.sessionId] ?? const _SessionPreferences();
    final parsedDiet = _parseVegetarianPreference(lower);
    final parsedBudget = _parseBudget(lower);
    final parsedMealQuery = _parseMealQuery(lower);
    final mergedDiet = parsedDiet ?? prior.vegetarian;
    final mergedBudget = parsedBudget ?? prior.maxBudget;
    final mergedMealQuery = parsedMealQuery ?? prior.mealQuery;
    final mergedDirections = asksDirections || prior.directionsRequested;

    _sessionPrefs[request.sessionId] = _SessionPreferences(
      vegetarian: mergedDiet,
      maxBudget: mergedBudget,
      mealQuery: mergedMealQuery,
      directionsRequested: mergedDirections,
    );

    if (mergedDiet == null && mergedBudget == null) {
      steps.add(
        AgentStepModel(
          stepNumber: 2,
          title: 'Missing dietary preference and budget',
          outcome: 'clarification_requested',
          summary: 'Neither dietary preference nor budget was provided; asking short clarification.',
          timestamp: now.add(const Duration(milliseconds: 60)),
        ),
      );
      _runs[runId] = AgentRunModel(
        id: runId,
        sessionId: request.sessionId,
        status: 'awaiting_clarification',
        userMessage: text,
        summary: 'Requested dietary preference and maximum budget.',
        createdAt: now,
        updatedAt: now.add(const Duration(milliseconds: 60)),
        steps: steps,
      );
      final res = ChatResponseModel(
        sessionId: request.sessionId,
        runId: runId,
        type: ChatResponseType.clarification,
        message: 'Would you like a vegetarian or non-vegetarian meal, and what is your maximum budget in rupees?',
      );
      _requestCache[request.requestId] = res;
      await _persistState();
      return res;
    }

    if (mergedDiet == null) {
      steps.add(
        AgentStepModel(
          stepNumber: 2,
          title: 'Budget identified; dietary preference missing',
          validatedInputs: {'maxBudget': mergedBudget},
          outcome: 'clarification_requested',
          summary:
              'Saved budget ₹${mergedBudget?.toInt()} and asked for vegetarian/non-vegetarian preference.',
          timestamp: now.add(const Duration(milliseconds: 60)),
        ),
      );
      _runs[runId] = AgentRunModel(
        id: runId,
        sessionId: request.sessionId,
        status: 'awaiting_clarification',
        userMessage: text,
        summary: 'Requested missing dietary preference.',
        createdAt: now,
        updatedAt: now.add(const Duration(milliseconds: 60)),
        steps: steps,
      );
      final res = ChatResponseModel(
        sessionId: request.sessionId,
        runId: runId,
        type: ChatResponseType.clarification,
        message: 'Would you prefer a vegetarian or non-vegetarian meal?',
      );
      _requestCache[request.requestId] = res;
      await _persistState();
      return res;
    }

    if (mergedBudget == null) {
      steps.add(
        AgentStepModel(
          stepNumber: 2,
          title: 'Dietary preference identified; budget missing',
          validatedInputs: {'vegetarian': mergedDiet},
          outcome: 'clarification_requested',
          summary:
              'Saved preference (${mergedDiet ? "vegetarian" : "non-vegetarian"}) and asked for maximum budget.',
          timestamp: now.add(const Duration(milliseconds: 60)),
        ),
      );
      _runs[runId] = AgentRunModel(
        id: runId,
        sessionId: request.sessionId,
        status: 'awaiting_clarification',
        userMessage: text,
        summary: 'Requested missing maximum budget.',
        createdAt: now,
        updatedAt: now.add(const Duration(milliseconds: 60)),
        steps: steps,
      );
      final res = ChatResponseModel(
        sessionId: request.sessionId,
        runId: runId,
        type: ChatResponseType.clarification,
        message: 'What is your maximum budget in rupees?',
      );
      _requestCache[request.requestId] = res;
      await _persistState();
      return res;
    }

    // Both constraints present -> search catalog and clear pending turn prefs.
    _sessionPrefs.remove(request.sessionId);

    steps.add(
      AgentStepModel(
        stepNumber: 2,
        title: 'Dietary preference and budget identified',
        validatedInputs: {
          'vegetarian': mergedDiet,
          'maxBudget': mergedBudget,
          'directionsRequested': mergedDirections,
        },
        outcome: 'completed',
        summary:
            'Resolved ${mergedDiet ? "vegetarian" : "non-vegetarian"} meal within ₹$mergedBudget.',
        timestamp: now.add(const Duration(milliseconds: 40)),
      ),
    );

    final match = _selectBestMatch(
      vegetarian: mergedDiet,
      maxBudget: mergedBudget,
      mealQuery: mergedMealQuery,
    );

    steps.add(
      AgentStepModel(
        stepNumber: 3,
        title: 'search_menu executed',
        toolName: 'search_menu',
        validatedInputs: {
          'vegetarian': mergedDiet,
          'maxBudget': mergedBudget,
          'mealQuery': ?mergedMealQuery,
          'currency': 'INR',
        },
        outcome: match != null ? 'match_found' : 'no_match',
        summary: match != null
            ? 'Found ${match.name} (${match.id}) at ₹${match.price}.'
            : 'No available items matched the dietary flag and inclusive budget.',
        timestamp: now.add(const Duration(milliseconds: 90)),
      ),
    );

    if (match == null) {
      _runs[runId] = AgentRunModel(
        id: runId,
        sessionId: request.sessionId,
        status: 'completed',
        userMessage: text,
        summary: 'No matching available menu item within ₹$mergedBudget.',
        createdAt: now,
        updatedAt: now.add(const Duration(milliseconds: 90)),
        steps: steps,
      );
      final res = ChatResponseModel(
        sessionId: request.sessionId,
        runId: runId,
        type: ChatResponseType.noMatch,
        message:
            'No available ${mergedDiet ? "vegetarian" : "non-vegetarian"} meal was found within ₹$mergedBudget. Try raising your budget or checking the other dietary option.',
      );
      _requestCache[request.requestId] = res;
      await _persistState();
      return res;
    }

    final restaurant = _restaurantById(match.restaurantId);
    final proposalId = 'prop_${_uuid.v4().substring(0, 8)}';
    final proposal = ProposalModel(
      id: proposalId,
      itemId: match.id,
      itemName: match.name,
      restaurantId: restaurant.id,
      restaurantName: restaurant.name,
      vegetarian: match.vegetarian,
      quantity: 1,
      unitPrice: match.price,
      total: match.price,
      currency: 'INR',
      status: 'pending',
      sandbox: true,
      directionsRequested: mergedDirections,
      latitude: restaurant.latitude,
      longitude: restaurant.longitude,
      runId: runId,
      sessionId: request.sessionId,
      description: match.description,
      createdAt: now,
    );
    _proposals[proposalId] = proposal;

    steps.addAll([
      AgentStepModel(
        stepNumber: 4,
        title: 'Matching item found',
        outcome: 'selected',
        summary:
            'Selected cheapest matching available item: ${match.name} (${match.id}) from ${restaurant.name}.',
        timestamp: now.add(const Duration(milliseconds: 120)),
      ),
      AgentStepModel(
        stepNumber: 5,
        title: 'prepare_order executed',
        toolName: 'prepare_order',
        validatedInputs: {
          'proposalId': proposalId,
          'itemId': match.id,
          'quantity': 1,
          'total': match.price,
          'maxBudget': mergedBudget,
        },
        outcome: 'pending',
        summary: 'Prepared sandbox pickup proposal $proposalId.',
        timestamp: now.add(const Duration(milliseconds: 150)),
      ),
      AgentStepModel(
        stepNumber: 6,
        title: 'Awaiting user approval',
        outcome: 'awaiting_approval',
        summary:
            'Proposal $proposalId requires explicit user confirmation before any order can be saved.',
        timestamp: now.add(const Duration(milliseconds: 160)),
      ),
    ]);

    _runs[runId] = AgentRunModel(
      id: runId,
      sessionId: request.sessionId,
      status: 'awaiting_approval',
      userMessage: text,
      summary: 'Prepared proposal for ${match.name} (₹${match.price}).',
      createdAt: now,
      updatedAt: now.add(const Duration(milliseconds: 160)),
      steps: steps,
    );

    final res = ChatResponseModel(
      sessionId: request.sessionId,
      runId: runId,
      type: ChatResponseType.proposal,
      message: LanguageHelper.proposalProposalReadyMessage(
        LanguageHelper.detect(text),
        total: match.price.round(),
      ),
      proposal: proposal,
    );
    _requestCache[request.requestId] = res;
    await _persistState();
    return res;
  }

  @override
  Future<ProposalModel> getProposal(
    String proposalId, {
    required String sessionId,
  }) async {
    await _ensureCatalogLoaded();
    await _delay();
    final proposal = _proposals[proposalId];
    if (proposal == null) {
      throw const AppException(
        code: 'PROPOSAL_NOT_FOUND',
        message: 'That proposal could not be found.',
        statusCode: 404,
      );
    }
    return proposal;
  }

  @override
  Future<ConfirmProposalResponseModel> confirmProposal(
    String proposalId, {
    required ConfirmProposalRequestModel request,
  }) async {
    await _ensureCatalogLoaded();
    await _delay();

    // Idempotent duplicate check (simulates server/DB unique idempotency index).
    final existingOrderId = _idempotencyOrderIndex[request.idempotencyKey];
    if (existingOrderId != null && _orders[existingOrderId] != null) {
      final existingOrder = _orders[existingOrderId]!;
      final existingProposal = _proposals[existingOrder.proposalId];
      return ConfirmProposalResponseModel(
        runId: existingOrder.runId ?? '',
        proposalId: existingOrder.proposalId,
        alreadyConfirmed: true,
        order: existingOrder,
        directionsAction: (existingProposal?.directionsRequested ?? false)
            ? DirectionsActionModel(
                allowed: true,
                type: 'open_directions',
                orderId: existingOrder.id,
                restaurantId: existingOrder.restaurantId,
                restaurantName: existingOrder.restaurantName,
                latitude: existingOrder.latitude,
                longitude: existingOrder.longitude,
              )
            : null,
        message: 'Existing confirmed sandbox order returned safely.',
      );
    }

    final proposal = _proposals[proposalId];
    if (proposal == null) {
      throw const AppException(
        code: 'PROPOSAL_NOT_FOUND',
        message: 'Proposal not found.',
        statusCode: 404,
      );
    }

    if (proposal.isCancelled) {
      throw const AppException(
        code: 'PROPOSAL_CANCELLED',
        message: 'This proposal was cancelled and can no longer be confirmed.',
        statusCode: 409,
      );
    }

    if (proposal.isConfirmed) {
      final matching = _orders.values
          .where((o) => o.proposalId == proposalId)
          .toList();
      if (matching.isNotEmpty) {
        final order = matching.first;
        return ConfirmProposalResponseModel(
          runId: order.runId ?? '',
          proposalId: proposalId,
          alreadyConfirmed: true,
          order: order,
        );
      }
    }

    // Freshness check against current catalog truth.
    final liveItem = currentCatalogItems
        .where((i) => i.id == proposal.itemId)
        .firstOrNull;
    final availableChanged = liveItem == null || !liveItem.available;
    final priceChanged =
        liveItem != null && liveItem.price != proposal.unitPrice;

    if (availableChanged || priceChanged) {
      final reason = availableChanged
          ? '${proposal.itemName} is no longer available.'
          : '${proposal.itemName} price changed from ₹${proposal.unitPrice} to ₹${liveItem.price}.';

      final staleProposal = proposal.copyWith(
        status: 'stale',
        staleReason: reason,
      );
      _proposals[proposalId] = staleProposal;

      // Determine budget constraint from run if present, otherwise use prior total.
      final run = proposal.runId != null ? _runs[proposal.runId!] : null;
      num budgetCeiling = proposal.total;
      if (run != null) {
        for (final step in run.steps) {
          final b = step.validatedInputs?['maxBudget'];
          if (b is num) {
            budgetCeiling = b;
            break;
          }
        }
      }

      final alt = _selectBestMatch(
        vegetarian: proposal.vegetarian,
        maxBudget: budgetCeiling,
      );

      ProposalModel? replacement;
      if (alt != null) {
        final restaurant = _restaurantById(alt.restaurantId);
        final repId = 'prop_${_uuid.v4().substring(0, 8)}';
        replacement = ProposalModel(
          id: repId,
          itemId: alt.id,
          itemName: alt.name,
          restaurantId: restaurant.id,
          restaurantName: restaurant.name,
          vegetarian: alt.vegetarian,
          quantity: 1,
          unitPrice: alt.price,
          total: alt.price,
          currency: 'INR',
          status: 'pending',
          sandbox: true,
          directionsRequested: proposal.directionsRequested,
          latitude: restaurant.latitude,
          longitude: restaurant.longitude,
          runId: proposal.runId,
          sessionId: proposal.sessionId,
          description: alt.description,
          createdAt: DateTime.now().toUtc(),
        );
        _proposals[repId] = replacement;
      }

      if (run != null) {
        final now = DateTime.now().toUtc();
        final updatedSteps = [...run.steps];
        updatedSteps.add(
          AgentStepModel(
            stepNumber: updatedSteps.length + 1,
            title: 'Freshness check failed (STALE_PROPOSAL)',
            toolName: 'confirm_order',
            validatedInputs: {'proposalId': proposalId},
            outcome: 'stale',
            summary: replacement != null
                ? '$reason Proposed alternative ${replacement.itemName} (₹${replacement.total}) for fresh approval.'
                : '$reason No alternative available within ₹$budgetCeiling.',
            timestamp: now,
          ),
        );
        _runs[run.id] = AgentRunModel(
          id: run.id,
          sessionId: run.sessionId,
          status: replacement != null ? 'awaiting_approval' : 'no_match',
          userMessage: run.userMessage,
          summary: reason,
          createdAt: run.createdAt,
          updatedAt: now,
          steps: updatedSteps,
        );
      }

      await _persistState();
      throw AppException(
        code: 'STALE_PROPOSAL',
        message: replacement != null
            ? '$reason A replacement proposal (${replacement.itemName} for ${replacement.formattedTotal}) requires your fresh approval.'
            : '$reason No other matching meal is available within budget.',
        statusCode: 409,
        retryable: false,
        details: {
          'reason': availableChanged ? 'availability_changed' : 'price_changed',
          'previousProposalId': proposalId,
          if (replacement != null) 'replacementProposal': replacement.toJson(),
        },
        replacementProposal: replacement,
      );
    }

    // Save confirmed sandbox order.
    final now = DateTime.now().toUtc();
    final orderId = 'ord_${_uuid.v4().substring(0, 8)}';
    final confirmedProposal = proposal.copyWith(status: 'confirmed');
    _proposals[proposalId] = confirmedProposal;

    final order = OrderModel(
      id: orderId,
      proposalId: proposalId,
      sessionId: request.sessionId,
      runId: proposal.runId,
      itemId: proposal.itemId,
      itemName: proposal.itemName,
      restaurantId: proposal.restaurantId,
      restaurantName: proposal.restaurantName,
      vegetarian: proposal.vegetarian,
      quantity: 1,
      unitPrice: proposal.unitPrice,
      total: proposal.total,
      currency: proposal.currency,
      status: 'sandbox_confirmed',
      sandbox: true,
      latitude: proposal.latitude,
      longitude: proposal.longitude,
      createdAt: now,
    );
    _orders[orderId] = order;
    _idempotencyOrderIndex[request.idempotencyKey] = orderId;

    if (proposal.runId != null && _runs[proposal.runId!] != null) {
      final run = _runs[proposal.runId!]!;
      final updatedSteps = [...run.steps];
      updatedSteps.addAll([
        AgentStepModel(
          stepNumber: updatedSteps.length + 1,
          title: 'User confirmed proposal',
          outcome: 'approved',
          summary: 'Explicit confirmation received for proposal $proposalId.',
          timestamp: now,
        ),
        AgentStepModel(
          stepNumber: updatedSteps.length + 2,
          title: 'confirm_order executed',
          toolName: 'confirm_order',
          validatedInputs: {
            'proposalId': proposalId,
            'idempotencyKey': request.idempotencyKey,
          },
          outcome: 'success',
          summary: 'Validated live catalog freshness and idempotency key.',
          timestamp: now.add(const Duration(milliseconds: 20)),
        ),
        AgentStepModel(
          stepNumber: updatedSteps.length + 3,
          title: 'Sandbox order saved',
          outcome: 'sandbox_confirmed',
          summary:
              'Saved sandbox order $orderId (${order.itemName}, ${order.formattedTotal}).',
          timestamp: now.add(const Duration(milliseconds: 40)),
        ),
      ]);
      _runs[run.id] = AgentRunModel(
        id: run.id,
        sessionId: run.sessionId,
        status: 'completed',
        userMessage: run.userMessage,
        summary: 'Sandbox order $orderId saved.',
        createdAt: run.createdAt,
        updatedAt: now.add(const Duration(milliseconds: 40)),
        steps: updatedSteps,
      );
    }

    await _persistState();

    final directionsAction = proposal.directionsRequested
        ? DirectionsActionModel(
            allowed: true,
            type: 'open_directions',
            orderId: order.id,
            restaurantId: order.restaurantId,
            restaurantName: order.restaurantName,
            latitude: order.latitude,
            longitude: order.longitude,
          )
        : null;

    return ConfirmProposalResponseModel(
      runId: proposal.runId ?? '',
      proposalId: proposalId,
      alreadyConfirmed: false,
      order: order,
      directionsAction: directionsAction,
    );
  }

  @override
  Future<CancelProposalResponseModel> cancelProposal(
    String proposalId, {
    required String sessionId,
  }) async {
    await _ensureCatalogLoaded();
    await _delay();
    final proposal = _proposals[proposalId];
    if (proposal == null) {
      throw const AppException(
        code: 'PROPOSAL_NOT_FOUND',
        message: 'Proposal not found.',
        statusCode: 404,
      );
    }
    if (proposal.isConfirmed) {
      throw const AppException(
        code: 'ALREADY_CONFIRMED',
        message: 'Confirmed orders cannot be cancelled via proposal cancel.',
        statusCode: 409,
      );
    }

    _proposals[proposalId] = proposal.copyWith(status: 'cancelled');

    if (proposal.runId != null && _runs[proposal.runId!] != null) {
      final now = DateTime.now().toUtc();
      final run = _runs[proposal.runId!]!;
      final updatedSteps = [...run.steps];
      updatedSteps.add(
        AgentStepModel(
          stepNumber: updatedSteps.length + 1,
          title: 'Proposal cancelled by user',
          outcome: 'cancelled',
          summary:
              'User cancelled proposal $proposalId. Zero orders were created.',
          timestamp: now,
        ),
      );
      _runs[run.id] = AgentRunModel(
        id: run.id,
        sessionId: run.sessionId,
        status: 'cancelled',
        userMessage: run.userMessage,
        summary: 'Proposal cancelled; no order saved.',
        createdAt: run.createdAt,
        updatedAt: now,
        steps: updatedSteps,
      );
    }

    await _persistState();
    return CancelProposalResponseModel(
      proposalId: proposalId,
      status: 'cancelled',
      runId: proposal.runId,
      message: 'Proposal cancelled. No sandbox order was created.',
    );
  }

  @override
  Future<List<OrderModel>> getOrders({required String sessionId}) async {
    await _ensureCatalogLoaded();
    await _delay();
    final list = _orders.values
        .where((o) => o.sessionId == null || o.sessionId == sessionId)
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<OrderModel?> getLastOrder({required String sessionId}) async {
    final orders = await getOrders(sessionId: sessionId);
    return orders.isNotEmpty ? orders.first : null;
  }

  @override
  Future<AgentRunModel> getRun(
    String runId, {
    required String sessionId,
  }) async {
    await _ensureCatalogLoaded();
    await _delay();
    final run = _runs[runId];
    if (run == null) {
      throw const AppException(
        code: 'RUN_NOT_FOUND',
        message: 'Agent run trace was not found.',
        statusCode: 404,
      );
    }
    return run;
  }

  @override
  Future<void> reportDeviceAction(
    String runId, {
    required DeviceActionReportRequest request,
  }) async {
    await _delay();
    final run = _runs[runId];
    if (run == null) return;
    final updatedSteps = [...run.steps];
    updatedSteps.add(
      AgentStepModel(
        stepNumber: updatedSteps.length + 1,
        title: 'Maps handoff attempted',
        toolName: 'open_directions',
        validatedInputs: {
          if (request.orderId != null) 'orderId': request.orderId,
          if (request.restaurantId != null)
            'restaurantId': request.restaurantId,
          if (request.latitude != null) 'latitude': request.latitude,
          if (request.longitude != null) 'longitude': request.longitude,
        },
        outcome: request.outcome,
        summary: request.message,
        timestamp: request.timestamp,
        error: request.outcome == 'failed' ? request.message : null,
      ),
    );
    _runs[runId] = AgentRunModel(
      id: run.id,
      sessionId: run.sessionId,
      status: run.status,
      userMessage: run.userMessage,
      summary: run.summary,
      createdAt: run.createdAt,
      updatedAt: request.timestamp,
      steps: updatedSteps,
    );
    await _persistState();
  }

  // --- Helpers matching catalog.json rules ---

  MockMenuItem? _selectBestMatch({
    required bool vegetarian,
    required num maxBudget,
    String? mealQuery,
  }) {
    final candidates = currentCatalogItems.where((item) {
      if (!item.available ||
          item.vegetarian != vegetarian ||
          item.price > maxBudget) {
        return false;
      }
      if (mealQuery == null || mealQuery.trim().isEmpty) return true;
      final q = mealQuery.trim().toLowerCase();
      final nameLower = item.name.toLowerCase();
      if (nameLower.contains(q)) return true;
      final tokens = q.split(RegExp(r'\s+')).where((t) => t.length >= 2);
      return tokens.isNotEmpty && tokens.every(nameLower.contains);
    }).toList();

    if (candidates.isEmpty) return null;

    // Rule from catalog.json: cheapest matching available item; break ties by item id
    candidates.sort((a, b) {
      final priceCmp = a.price.compareTo(b.price);
      if (priceCmp != 0) return priceCmp;
      return a.id.compareTo(b.id);
    });
    return candidates.first;
  }

  String? _parseMealQuery(String lower) {
    final normalized = lower.replaceAll(RegExp(r'\s+'), ' ').trim();
    final uniqueNames = currentCatalogItems
        .map((e) => e.name.trim().toLowerCase())
        .toSet()
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in uniqueNames) {
      if (normalized.contains(name)) return name;
      final tokens = name
          .split(' ')
          .where((t) => t != 'veg' && t != 'vegetarian' && t != 'meal')
          .toList();
      if (tokens.length >= 2 && tokens.every(normalized.contains)) {
        return tokens.join(' ');
      }
    }
    return null;
  }

  _MockRestaurant _restaurantById(String id) {
    return _restaurants.firstWhere(
      (r) => r.id == id,
      orElse: () => _restaurants.first,
    );
  }

  bool _isUnsupportedExternalRequest(String lower) {
    return lower.contains('swiggy') ||
        lower.contains('zomato') ||
        lower.contains('uber eats') ||
        lower.contains('doordash') ||
        lower.contains('pay ') ||
        lower.contains('payment') ||
        lower.contains('credit card') ||
        lower.contains('upi');
  }

  bool _mentionsDirections(String lower) {
    return lower.contains('direction') ||
        lower.contains('map') ||
        lower.contains('how to get') ||
        lower.contains('route') ||
        lower.contains('kaatu') ||
        lower.contains('vazhi') ||
        lower.contains('வழி') ||
        lower.contains('navigate');
  }

  bool _mentionsLastOrder(String lower) {
    return lower.contains('last order') ||
        lower.contains('previous order') ||
        lower.contains('recent order') ||
        lower.contains('kadasi order') ||
        lower.contains('கடைசி');
  }

  bool? _parseVegetarianPreference(String lower) {
    final nonVegRegex = RegExp(
      r'\b(non[\s-]?veg|non[\s-]?vegetarian|nonveg|asaiva|chicken|meat|mutton|fish|egg)\b|அசைவ|சிக்கன்',
    );
    if (nonVegRegex.hasMatch(lower)) {
      return false;
    }
    final vegRegex = RegExp(r'\b(veg|vegetarian|saiva|paneer|vegan)\b|சைவ');
    if (vegRegex.hasMatch(lower)) {
      return true;
    }
    return null;
  }

  num? _parseBudget(String lower) {
    final match = RegExp(
      r'(?:rs\.?|inr|rupees?|rooba|under|within|below|max(?:imum)?|budget(?:\s+of)?|no\s+more\s+than|₹)\s*(\d+(?:\.\d+)?)|(\d+(?:\.\d+)?)\s*(?:rs\.?|inr|rupees?|rooba|kulla|₹|ரூபாய்)',
    ).firstMatch(lower);
    if (match != null) {
      final raw = match.group(1) ?? match.group(2);
      if (raw != null) {
        return num.tryParse(raw);
      }
    }
    if (lower.contains('இருநூறு')) return 200;
    if (lower.contains('நூறு')) return 100;
    if (lower.contains('முந்நூறு')) return 300;
    // Single standalone number during a follow-up turn (e.g. "200")
    final standalone = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*$').firstMatch(lower);
    if (standalone != null) {
      return num.tryParse(standalone.group(1)!);
    }
    return null;
  }

  void _hydrateFromStorage() {
    final proposalsRaw = _storage.readJsonMap(StorageKeys.mockProposals);
    if (proposalsRaw != null) {
      for (final entry in proposalsRaw.entries) {
        if (entry.value is Map) {
          try {
            _proposals[entry.key] = ProposalModel.fromJson(
              entry.value.map((k, v) => MapEntry(k.toString(), v)),
            );
          } catch (_) {}
        }
      }
    }

    final ordersRaw = _storage.readJsonMap(StorageKeys.mockOrders);
    if (ordersRaw != null) {
      final items = ordersRaw['orders'];
      if (items is Map) {
        for (final entry in items.entries) {
          if (entry.value is Map) {
            try {
              _orders[entry.key] = OrderModel.fromJson(
                entry.value.map((k, v) => MapEntry(k.toString(), v)),
              );
            } catch (_) {}
          }
        }
      }
      final idx = ordersRaw['idempotencyIndex'];
      if (idx is Map) {
        for (final entry in idx.entries) {
          _idempotencyOrderIndex[entry.key] = entry.value.toString();
        }
      }
    }

    final runsRaw = _storage.readJsonMap(StorageKeys.mockRuns);
    if (runsRaw != null) {
      for (final entry in runsRaw.entries) {
        if (entry.value is Map) {
          try {
            _runs[entry.key] = AgentRunModel.fromJson(
              entry.value.map((k, v) => MapEntry(k.toString(), v)),
            );
          } catch (_) {}
        }
      }
    }

    final ovRaw = _storage.readJsonMap(StorageKeys.mockCatalogOverrides);
    if (ovRaw != null) {
      for (final entry in ovRaw.entries) {
        if (entry.value is Map) {
          _overrides[entry.key] = _ItemOverride(
            available: entry.value['available'] as bool?,
            price: entry.value['price'] as num?,
          );
        }
      }
    }
  }

  Future<void> _persistState() async {
    await _storage.writeJsonMap(
      StorageKeys.mockProposals,
      _proposals.map((k, v) => MapEntry(k, v.toJson())),
    );
    await _storage.writeJsonMap(StorageKeys.mockOrders, {
      'orders': _orders.map((k, v) => MapEntry(k, v.toJson())),
      'idempotencyIndex': _idempotencyOrderIndex,
    });
    await _storage.writeJsonMap(
      StorageKeys.mockRuns,
      _runs.map((k, v) => MapEntry(k, v.toJson())),
    );
    await _storage.writeJsonMap(
      StorageKeys.mockCatalogOverrides,
      _overrides.map(
        (k, v) => MapEntry(k, {
          if (v.available != null) 'available': v.available,
          if (v.price != null) 'price': v.price,
        }),
      ),
    );
  }

  static List<_MockRestaurant> _defaultRestaurants() => const [
    _MockRestaurant(
      id: 'r1',
      name: 'Green Bowl (fictional)',
      latitude: 11.01,
      longitude: 76.95,
    ),
    _MockRestaurant(
      id: 'r2',
      name: 'Lunch Box (fictional)',
      latitude: 11.02,
      longitude: 76.96,
    ),
  ];

  static List<MockMenuItem> _defaultItems() => const [
    MockMenuItem(
      id: 'm1',
      restaurantId: 'r1',
      name: 'Veg Rice Bowl',
      vegetarian: true,
      price: 180,
      available: true,
      description: 'Rice and vegetables.',
    ),
    MockMenuItem(
      id: 'm2',
      restaurantId: 'r1',
      name: 'Paneer Wrap',
      vegetarian: true,
      price: 220,
      available: true,
      description: 'Paneer and vegetables in a wrap.',
    ),
    MockMenuItem(
      id: 'm3',
      restaurantId: 'r1',
      name: 'Veg Mini Meal',
      vegetarian: true,
      price: 120,
      available: false,
      description: 'A small vegetarian meal.',
    ),
    MockMenuItem(
      id: 'm4',
      restaurantId: 'r2',
      name: 'Veg Lunch Box',
      vegetarian: true,
      price: 160,
      available: true,
      description: 'Vegetarian lunch.',
    ),
    MockMenuItem(
      id: 'm5',
      restaurantId: 'r2',
      name: 'Chicken Rice Bowl',
      vegetarian: false,
      price: 190,
      available: true,
      description: 'Chicken with rice.',
    ),
    MockMenuItem(
      id: 'm6',
      restaurantId: 'r2',
      name: 'Premium Veg Meal',
      vegetarian: true,
      price: 280,
      available: true,
      description: 'A larger vegetarian meal.',
    ),
  ];
}

class _SessionPreferences {
  const _SessionPreferences({
    this.vegetarian,
    this.maxBudget,
    this.mealQuery,
    this.directionsRequested = false,
  });

  final bool? vegetarian;
  final num? maxBudget;
  final String? mealQuery;
  final bool directionsRequested;
}

class _MockRestaurant {
  const _MockRestaurant({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String name;
  final double latitude;
  final double longitude;
}

class MockMenuItem {
  const MockMenuItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.vegetarian,
    required this.price,
    required this.available,
    required this.description,
  });

  final String id;
  final String restaurantId;
  final String name;
  final bool vegetarian;
  final num price;
  final bool available;
  final String description;

  MockMenuItem copyWith({bool? available, num? price}) {
    return MockMenuItem(
      id: id,
      restaurantId: restaurantId,
      name: name,
      vegetarian: vegetarian,
      price: price ?? this.price,
      available: available ?? this.available,
      description: description,
    );
  }
}

class _ItemOverride {
  const _ItemOverride({this.available, this.price});
  final bool? available;
  final num? price;
}
