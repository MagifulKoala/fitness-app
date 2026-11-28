import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/exercise_stats.dart';
import '../models/exercise_log.dart';

const _tabular = [FontFeature.tabularFigures()];

/// One session in the exercise progress list: day of month and weekday on the
/// left, the sets in short form (`13/13/9 @ 56 kg`), then
/// `[Push · ]3 sets · 35 reps`. Tap to open the detail sheet.
class LogCard extends StatelessWidget {
  final ExerciseLog log;

  /// Shown before the totals when not null (the all-workouts view).
  final String? workoutName;
  final VoidCallback? onTap;

  const LogCard({super.key, required this.log, this.workoutName, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final sub = setsAndReps(log.sets);
    return Card.filled(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Column(
                    children: [
                      Text(
                        '${log.date.day}',
                        style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: _tabular),
                      ),
                      Text(DateFormat('EEE').format(log.date),
                          style:
                              theme.textTheme.bodySmall?.copyWith(color: muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatSets(log.sets),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontFeatures: _tabular),
                      ),
                      Text(
                        workoutName == null ? sub : '$workoutName · $sub',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The oldest and newest session in the selected period side by side, raw
/// sets only: no metric decides what "better" means.
class PeriodSpanStrip extends StatelessWidget {
  final ExerciseLog first;
  final ExerciseLog last;

  /// Line under the two sessions, e.g. `23 sessions in this period`.
  final String caption;

  /// Dates outside this year show the year. Defaults to `DateTime.now()`.
  final DateTime? now;

  const PeriodSpanStrip({
    super.key,
    required this.first,
    required this.last,
    required this.caption,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final single = identical(first, last) || first.id == last.id;
    final year = (now ?? DateTime.now()).year;
    String day(DateTime d) =>
        DateFormat(d.year == year ? 'd MMM' : 'd MMM yyyy').format(d);

    Widget side(String label, ExerciseLog log, CrossAxisAlignment align) =>
        Expanded(
          child: Column(
            crossAxisAlignment: align,
            children: [
              Text(
                label.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                    color: muted, letterSpacing: 0.6),
              ),
              const SizedBox(height: 2),
              Text(
                formatSets(log.sets),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600, fontFeatures: _tabular),
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: single
                ? [
                    side('Only session · ${day(first.date)}', first,
                        CrossAxisAlignment.start),
                  ]
                : [
                    side('First · ${day(first.date)}', first,
                        CrossAxisAlignment.start),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.arrow_forward, size: 20, color: muted),
                    ),
                    side('Last · ${day(last.date)}', last,
                        CrossAxisAlignment.end),
                  ],
          ),
          const SizedBox(height: 10),
          Text(caption,
              style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      ),
    );
  }
}
