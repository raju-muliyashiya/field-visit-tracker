import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/visit.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({required this.status, super.key});

  final VisitSyncStatus status;

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(status);

    return Semantics(
      container: true,
      label: 'Synchronization status: ${style.label}',
      child: ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: style.background,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(style.icon, color: style.foreground, size: 16),
              const SizedBox(width: AppSpacing.xs),
              Text(
                style.label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: style.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _SyncStatusStyle _styleFor(VisitSyncStatus status) {
    return switch (status) {
      VisitSyncStatus.pending => const _SyncStatusStyle(
        label: 'Pending',
        icon: Icons.schedule_rounded,
        foreground: AppColors.pending,
        background: AppColors.pendingSoft,
      ),
      VisitSyncStatus.synced => const _SyncStatusStyle(
        label: 'Synced',
        icon: Icons.check_circle_outline_rounded,
        foreground: AppColors.synced,
        background: AppColors.syncedSoft,
      ),
      VisitSyncStatus.failed => const _SyncStatusStyle(
        label: 'Retry required',
        icon: Icons.error_outline_rounded,
        foreground: AppColors.failed,
        background: AppColors.failedSoft,
      ),
    };
  }
}

class _SyncStatusStyle {
  const _SyncStatusStyle({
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
