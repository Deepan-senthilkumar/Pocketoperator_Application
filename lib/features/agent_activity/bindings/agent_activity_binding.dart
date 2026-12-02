import 'package:get/get.dart';

import '../controllers/agent_activity_controller.dart';

class AgentActivityBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<AgentActivityController>(
      AgentActivityController(assistantRepository: Get.find()),
    );
  }
}
