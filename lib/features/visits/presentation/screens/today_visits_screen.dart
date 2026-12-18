import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_loading_state.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/entities/visit.dart';
import '../../domain/services/sync_service.dart';
import '../providers/sync_controller.dart';
import '../providers/visit_providers.dart';
import '../widgets/sync_summary_card.dart';
import '../widgets/visit_card.dart';

class TodayVisitsScreen extends ConsumerWidget {
  const TodayVisitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentDay = ref.watch(currentDayProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding = constraints.maxWidth >= 700
                    ? AppSpacing.xl
                    : AppSpacing.lg;

                return RefreshIndicator(
                  onRefresh: () => _refresh(context, ref),
                  child: CustomScrollView(
                    key: ValueKey<String>(currentDay),
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: <Widget>[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            AppSpacing.xl,
                            horizontalPadding,
                            AppSpacing.lg,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              _Header(now: now),
                              const SizedBox(height: AppSpacing.xl),
                              _DashboardSummary(
                                isWide: constraints.maxWidth >= 700,
                                onSync: () => _manualSync(context, ref),
                              ),
                              const SizedBox(height: AppSpacing.xl),
                              if (constraints.maxWidth >= 700)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: SizedBox(
                                    width: 220,
                                    child: _AddVisitButton(
                                      onPressed: () => _openLogVisit(context),
                                    ),
                                  ),
                                )
                              else
                                _AddVisitButton(
                                  onPressed: () => _openLogVisit(context),
                                ),
                              const SizedBox(height: AppSpacing.xxl),
                              SectionHeader(
                                title: 'Today’s visits',
                                trailing: Text(
                                  'Newest first',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _TodayVisitsSliver(
                        horizontalPadding: horizontalPadding,
                        onAddVisit: () => _openLogVisit(context),
                        onRetry: () => ref.invalidate(todayVisitsProvider),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _openLogVisit(BuildContext context) {
    context.pushNamed(AppRoute.logVisit.name);
  }

  Future<void> _manualSync(BuildContext context, WidgetRef ref) async {
    await ref
        .read(syncControllerProvider.notifier)
        .synchronize(SyncTrigger.manual);
    if (context.mounted) {
      _showSyncMessage(context, ref.read(syncControllerProvider));
    }
  }

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    ref.read(currentDayProvider.notifier).refresh();
    await ref
        .read(syncControllerProvider.notifier)
        .synchronize(SyncTrigger.manual);

    // SQLite already streams every relevant change. Recreate the stream only
    // when it is currently in an error state and needs a fresh subscription.
    if (ref.read(todayVisitsProvider).hasError) {
      ref.invalidate(todayVisitsProvider);
      try {
        await ref.read(todayVisitsProvider.future);
      } on Object {
        // The dashboard renders the stream error state.
      }
    }
    if (context.mounted) {
      _showSyncMessage(context, ref.read(syncControllerProvider));
    }
  }

  void _showSyncMessage(
    BuildContext context,
    AsyncValue<SyncViewState> syncState,
  ) {
    final message = syncState.hasError
        ? 'Sync could not start. Your visits are safe on this device.'
        : syncState.value?.lastResult?.message;
    if (message == null) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _DashboardSummary extends ConsumerWidget {
  const _DashboardSummary({required this.isWide, required this.onSync});

  final bool isWide;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalCount = ref.watch(
      todayVisitsProvider.select((state) => state.value?.length ?? 0),
    );
    final counts =
        ref.watch(syncCountsProvider).value ?? const VisitSyncCounts();
    final syncState = ref.watch(syncControllerProvider);

    return RepaintBoundary(
      child: _SummaryLayout(
        isWide: isWide,
        totalCount: totalCount,
        counts: counts,
        isSyncing: syncState.isLoading,
        statusMessage: syncState.value?.lastResult?.message,
        onSync: onSync,
      ),
    );
  }
}

class _TodayVisitsSliver extends ConsumerWidget {
  const _TodayVisitsSliver({
    required this.horizontalPadding,
    required this.onAddVisit,
    required this.onRetry,
  });

  final double horizontalPadding;
  final VoidCallback onAddVisit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visitsAsync = ref.watch(todayVisitsProvider);
    final visits = visitsAsync.value;

    return SliverMainAxisGroup(
      slivers: <Widget>[
        if (visitsAsync.hasError && visits != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                AppSpacing.lg,
                horizontalPadding,
                0,
              ),
              child: _InlineErrorBanner(onRetry: onRetry),
            ),
          ),
        if (visits == null && visitsAsync.isLoading)
          const SliverToBoxAdapter(
            child: SizedBox(height: 320, child: AppLoadingState()),
          )
        else if (visits == null && visitsAsync.hasError)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 360,
              child: AppErrorState(
                title: 'Visits are unavailable',
                message: 'Fieldline could not read visits from this device. Your saved data has not been changed.',
                onRetry: onRetry,
              ),
            ),
          )
        else if (visits != null && visits.isEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 420,
              child: AppEmptyState(
                title: 'No visits recorded yet',
                message: 'Log the first shop visit. It will be saved on this device immediately.',
                actionLabel: 'Add Visit',
                onAction: onAddVisit,
              ),
            ),
          )
        else if (visits != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.lg,
              horizontalPadding,
              AppSpacing.xxxl,
            ),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index.isOdd) {
                  return const SizedBox(height: AppSpacing.md);
                }
                final visit = visits[index ~/ 2];
                return VisitCard(key: ValueKey<String>(visit.id), visit: visit);
              }, childCount: visits.length * 2 - 1),
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.now});

  /// Cached: constructing a [DateFormat] does locale lookup and pattern
  /// parsing on every call.
  static final DateFormat _dateFormat = DateFormat('EEEE, d MMMM');

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final date = _dateFormat.format(now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'FIELDLINE',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppColors.primary, letterSpacing: 1.6),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Today’s visits', style: Theme.of(context).textTheme.displaySmall),
        const SizedBox(height: AppSpacing.xs),
        Text(date, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(
              Icons.offline_pin_outlined,
              color: AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Every visit is saved on this device first.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryLayout extends StatelessWidget {
  const _SummaryLayout({
    required this.isWide,
    required this.totalCount,
    required this.counts,
    required this.isSyncing,
    required this.onSync,
    this.statusMessage,
  });

  final bool isWide;
  final int totalCount;
  final VisitSyncCounts counts;
  final bool isSyncing;
  final VoidCallback onSync;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final countCard = _VisitCountCard(count: totalCount);
    final syncCard = SyncSummaryCard(
      pendingCount: counts.pending,
      syncedCount: counts.synced,
      failedCount: counts.failed,
      isSyncing: isSyncing,
      statusMessage: statusMessage,
      onSync: onSync,
    );

    if (!isWide) {
      return Column(
        children: <Widget>[
          countCard,
          const SizedBox(height: AppSpacing.md),
          syncCard,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(flex: 2, child: countCard),
          const SizedBox(width: AppSpacing.md),
          Expanded(flex: 3, child: syncCard),
        ],
      ),
    );
  }
}

class _VisitCountCard extends StatelessWidget {
  const _VisitCountCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadii.panel),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.route_outlined,
            color: AppColors.primarySoft,
            size: 24,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            '$count',
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(color: AppColors.surface),
          ),
          Text(
            count == 1 ? 'visit recorded today' : 'visits recorded today',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.primarySoft),
          ),
        ],
      ),
    );
  }
}

class _AddVisitButton extends StatelessWidget {
  const _AddVisitButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppPrimaryButton(
      key: const Key('addVisitButton'),
      label: 'Add Visit',
      icon: Icons.add_rounded,
      onPressed: onPressed,
    );
  }
}

class _InlineErrorBanner extends StatelessWidget {
  const _InlineErrorBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.failedSoft,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.failed,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Text(
              'The visit list could not refresh. Showing saved data.',
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Reload')),
        ],
      ),
    );
  }
}
