import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/maps_service.dart';
import '../../../data/models/device_action_model.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/assistant_repository.dart';
import '../../../data/repositories/order_repository.dart';

/// ViewModel/Controller for persistent backend-backed sandbox order history.
class OrderHistoryController extends GetxController {
  OrderHistoryController({
    required this._orderRepository,
    required this._assistantRepository,
    required this._mapsService,
  });

  final OrderRepository _orderRepository;
  final AssistantRepository _assistantRepository;
  final MapsService _mapsService;

  final RxList<OrderModel> orders = <OrderModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxnString errorMessage = RxnString();
  final Rxn<MapsLaunchResult> lastMapsResult = Rxn<MapsLaunchResult>();
  final RxnString launchingOrderId = RxnString();

  @override
  void onInit() {
    super.onInit();
    fetchOrders();
  }

  Future<void> fetchOrders() async {
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final fetched = await _orderRepository.fetchOrders();
      orders.assignAll(fetched);
    } on AppException catch (e) {
      errorMessage.value = e.message;
    } catch (_) {
      errorMessage.value =
          'Could not load sandbox order history from the backend.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Launches Maps handoff for an existing confirmed order and reports the
  /// observed outcome without modifying any order state.
  Future<void> openDirections(OrderModel order) async {
    if (launchingOrderId.value != null) return;
    launchingOrderId.value = order.id;

    try {
      final result = await _mapsService.openDirections(
        latitude: order.latitude,
        longitude: order.longitude,
        restaurantName: order.restaurantName,
      );
      lastMapsResult.value = result;

      final runId = order.runId;
      if (runId != null && runId.isNotEmpty) {
        try {
          await _assistantRepository.reportDirectionsOutcome(
            runId: runId,
            result: result,
            orderId: order.id,
            restaurantId: order.restaurantId,
          );
        } catch (_) {}
      }
    } finally {
      launchingOrderId.value = null;
    }
  }

  void dismissMapsBanner() => lastMapsResult.value = null;

  void openRunTrace(String runId) {
    Get.toNamed(AppRoutes.agentActivity, arguments: {'runId': runId});
  }
}
