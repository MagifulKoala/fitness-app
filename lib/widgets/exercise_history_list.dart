import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/exercise_stats.dart';
import '../models/exercise_log.dart';
import '../models/workout.dart';

/// Earlier sessions of an exercise under the `LastSessionCard`, newest first:
/// one compact row per log (`20/11  8/8/7 @ 60 kg`), then "See all in
/// Progress". With [showWorkout] each row also names its workout (the
/// all-workouts view).
class ExerciseHistoryList extends StatelessWidget {
  /// The sessions to list, already filtered, ordered and limited.
  final List<ExerciseLog> logs;
  final bool showWorkout;
  final Map<String, Workout> workoutsById;
  final ValueChanged<ExerciseLog>? onTapLog;
  final VoidCallback? onSeeAll;

  /// Defaults to `DateTime.now()`; fixed in tests.
  final DateTime? now;

  const ExerciseHistoryList({
    super.key,
    required this.logs,
    required this.showWorkout,
    required this.workoutsById,
    this.onTapLog,
    this.onSeeAll,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final year = (now ?? DateTime.now()).year;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 4),
          child: Text('History', style: theme.textTheme.titleSmall),
        ),
        for (final log in logs)
          InkWell(
            onTap: onTapLog == null ? null : () => onTapLog!(log),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              decoration: BoxDecoration(
                border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      DateFormat(log.date.year == year ? 'dd/MM' : 'dd/MM/yy')
                          .format(log.date),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatSets(log.sets),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (showWorkout)
                          Text(
                            workoutLabel(log, workoutsById) ?? 'No workout',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: muted),
                          ),
                      ],
                    ),
                  ),
                  if (onTapLog != null)
                    Icon(Icons.chevron_right, size: 18, color: muted),
                ],
              ),
            ),
          ),
        if (onSeeAll != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onSeeAll,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward, size: 16),
              label: const Text('See all in Progress'),
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 0)),
            ),
          ),
      ],
    );
  }
}
