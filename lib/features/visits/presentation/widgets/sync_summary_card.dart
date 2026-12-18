import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';

class SyncSummaryCard extends StatelessWidget {
  const SyncSummaryCard({
    required this.pendingCount,
    required this.syncedCount,
    required this.failedCount,
    required this.isSyncing,
    required this.onSync,
    this.statusMessage,
    super.key,
  });

  final int pendingCount;
  final int syncedCount;
  final int failedCount;
  final bool isSyncing;
  final VoidCallback? onSync;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final unsyncedCount = pendingCount + failedCount;
    final state = _summaryState(unsyncedCount);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.panel),
        border: Border.all(color: state.foreground.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: state.background,
                  shape: BoxShape.circle,
                ),
                child: isSyncing
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: state.foreground,
                        ),
                      )
                    : Icon(state.icon, color: state.foreground, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      state.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (statusMessage != null)
                      Text(
                        statusMessage!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.md,
            children: <Widget>[
              _SyncCount(
                label: 'Pending',
                count: pendingCount,
                color: AppColors.pending,
              ),
              _SyncCount(
                label: 'Synced',
                count: syncedCount,
                color: AppColors.synced,
              ),
              _SyncCount(
                label: 'Failed',
                count: failedCount,
                color: AppColors.failed,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            onPressed: isSyncing || unsyncedCount == 0 ? null : onSync,
            icon: Icon(
              failedCount > 0 ? Icons.replay_rounded : Icons.sync_rounded,
            ),
            label: Text(
              isSyncing
                  ? 'Syncing'
                  : failedCount > 0
                  ? 'Retry sync'
                  : unsyncedCount > 0
                  ? 'Sync now'
                  : 'Up to date',
            ),
          ),
        ],
      ),
    );
  }

  _SummaryState _summaryState(int unsyncedCount) {
    if (isSyncing) {
      return const _SummaryState(
        label: 'Syncing visits',
        icon: Icons.sync_rounded,
        foreground: AppColors.syncing,
        background: AppColors.syncingSoft,
      );
    }
    if (failedCount > 0) {
      return const _SummaryState(
        label: 'Retry required',
        icon: Icons.error_outline_rounded,
        foreground: AppColors.failed,
        background: AppColors.failedSoft,
      );
    }
    if (unsyncedCount > 0) {
      return const _SummaryState(
        label: 'Waiting to sync',
        icon: Icons.schedule_rounded,
        foreground: AppColors.pending,
        background: AppColors.pendingSoft,
      );
    }
    return const _SummaryState(
      label: 'All visits synced',
      icon: Icons.check_circle_outline_rounded,
      foreground: AppColors.synced,
      background: AppColors.syncedSoft,
    );
  }
}

class _SummaryState {
  const _SummaryState({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
}

class _SyncCount extends StatelessWidget {
  const _SyncCount({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count $label',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('$count', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(width: AppSpacing.xs),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
