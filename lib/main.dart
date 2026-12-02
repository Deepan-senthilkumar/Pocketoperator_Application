import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app/bindings/initial_binding.dart';
import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';
import 'app/theme/app_theme.dart';
import 'core/services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = await StorageService.init();
  runApp(PocketOperatorApp(storageService: storageService));
}

class PocketOperatorApp extends StatelessWidget {
  const PocketOperatorApp({super.key, required this.storageService});

  final StorageService storageService;

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Pocket Operator',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialBinding: InitialBinding(storageService: storageService),
      initialRoute: AppRoutes.assistant,
      getPages: AppPages.pages,
      defaultTransition: Transition.cupertino,
    );
  }
}
