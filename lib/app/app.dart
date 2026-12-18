import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../features/visits/presentation/providers/sync_controller.dart';
import 'router.dart';

class FieldlineApp extends ConsumerStatefulWidget {
  const FieldlineApp({super.key});

  @override
  ConsumerState<FieldlineApp> createState() => _FieldlineAppState();
}

class _FieldlineAppState extends ConsumerState<FieldlineApp> {
  @override
  void initState() {
    super.initState();
    ref.read(syncCoordinatorProvider).start();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Fieldline',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
