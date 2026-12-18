import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/visit.dart';
import 'sync_status_badge.dart';

class VisitCard extends StatelessWidget {
  const VisitCard({required this.visit, super.key});

  static final DateFormat _timeFormat = DateFormat.jm();

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final time = _timeFormat.format(visit.createdAt);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(visit.shopName, style: textTheme.titleMedium),
                SyncStatusBadge(status: visit.syncStatus),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  _outcomeIcon(visit.outcome),
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    visit.outcome.label,
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (visit.note.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                visit.note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                _MetadataItem(icon: Icons.schedule_rounded, label: time),
                if (visit.retryCount > 0)
                  _MetadataItem(
                    icon: Icons.replay_rounded,
                    label: visit.retryCount == 1
                        ? '1 attempt'
                        : '${visit.retryCount} attempts',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _outcomeIcon(VisitOutcome outcome) {
    return switch (outcome) {
      VisitOutcome.successful => Icons.check_circle_outline_rounded,
      VisitOutcome.followUpRequired => Icons.event_repeat_rounded,
      VisitOutcome.notAvailable => Icons.storefront_outlined,
      VisitOutcome.rejected => Icons.do_not_disturb_alt_outlined,
    };
  }
}

class _MetadataItem extends StatelessWidget {
  const _MetadataItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, color: AppColors.inkMuted, size: 16),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
