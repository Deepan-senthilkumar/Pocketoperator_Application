import 'package:get/get.dart';

import '../controllers/order_review_controller.dart';

class OrderReviewBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<OrderReviewController>(
      OrderReviewController(
        orderRepository: Get.find(),
        assistantRepository: Get.find(),
        mapsService: Get.find(),
      ),
    );
  }
}
