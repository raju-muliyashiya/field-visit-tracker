import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/visits/presentation/screens/log_visit_screen.dart';
import '../features/visits/presentation/screens/today_visits_screen.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoute.today.path,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoute.today.path,
        name: AppRoute.today.name,
        builder: (context, state) => const TodayVisitsScreen(),
      ),
      GoRoute(
        path: AppRoute.logVisit.path,
        name: AppRoute.logVisit.name,
        builder: (context, state) => const LogVisitScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
