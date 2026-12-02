import 'package:get/get.dart';

import '../controllers/assistant_controller.dart';

/// Feature-level binding for the Assistant view.
class AssistantBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AssistantController>()) {
      Get.put<AssistantController>(
        AssistantController(
          assistantRepository: Get.find(),
          speechService: Get.find(),
          mapsService: Get.find(),
        ),
      );
    }
  }
}
