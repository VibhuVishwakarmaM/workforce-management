import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:worker_app/app/router/app_router.dart';
import 'package:worker_app/app/theme/app_theme.dart';
import 'package:worker_app/core/constants/app_constants.dart';

/// Root application widget configured with Riverpod, GoRouter, and Material 3 theme.
class WorkerApp extends ConsumerWidget {
  const WorkerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
