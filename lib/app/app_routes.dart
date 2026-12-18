enum AppRoute {
  today(path: '/'),
  logVisit(path: '/log-visit');

  const AppRoute({required this.path});

  final String path;
}
