import 'package:get/get.dart';

import '../../features/agent_activity/bindings/agent_activity_binding.dart';
import '../../features/agent_activity/views/agent_activity_view.dart';
import '../../features/assistant/bindings/assistant_binding.dart';
import '../../features/assistant/views/assistant_view.dart';
import '../../features/order_history/bindings/order_history_binding.dart';
import '../../features/order_history/views/order_history_view.dart';
import '../../features/order_review/bindings/order_review_binding.dart';
import '../../features/order_review/views/order_review_view.dart';
import 'app_routes.dart';

/// GetX route table binding each feature view to its MVVM binding.
class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: AppRoutes.assistant,
      page: () => const AssistantView(),
      binding: AssistantBinding(),
    ),
    GetPage(
      name: AppRoutes.orderReview,
      page: () => const OrderReviewView(),
      binding: OrderReviewBinding(),
    ),
    GetPage(
      name: AppRoutes.orderHistory,
      page: () => const OrderHistoryView(),
      binding: OrderHistoryBinding(),
    ),
    GetPage(
      name: AppRoutes.agentActivity,
      page: () => const AgentActivityView(),
      binding: AgentActivityBinding(),
    ),
  ];
}
