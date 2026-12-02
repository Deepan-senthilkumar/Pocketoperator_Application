import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/network/dio_client.dart';
import '../../core/services/maps_service.dart';
import '../../core/services/speech_service.dart';
import '../../core/services/storage_service.dart';
import '../../data/repositories/assistant_repository.dart';
import '../../data/repositories/order_repository.dart';
import '../../data/services/api_service.dart';
import '../../data/services/mock_api_service.dart';
import '../../data/services/real_api_service.dart';

/// Registers app-wide dependencies once at startup.
/// Switches between [MockApiService] and [RealApiService] exclusively via [AppConfig.useMockApi].
class InitialBinding extends Bindings {
  InitialBinding({required this.storageService});

  final StorageService storageService;

  @override
  void dependencies() {
    Get.put<StorageService>(storageService, permanent: true);

    Get.put<ApiService>(
      AppConfig.useMockApi
          ? MockApiService(storage: storageService)
          : RealApiService(client: DioClient()),
      permanent: true,
    );

    Get.put<MapsService>(MapsService(), permanent: true);
    Get.put<SpeechService>(SpeechService(), permanent: true);

    Get.put<AssistantRepository>(
      AssistantRepository(
        apiService: Get.find<ApiService>(),
        storageService: storageService,
      ),
      permanent: true,
    );

    Get.put<OrderRepository>(
      OrderRepository(
        apiService: Get.find<ApiService>(),
        storageService: storageService,
      ),
      permanent: true,
    );
  }
}
