import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/exercise_stats.dart';
import '../models/exercise_log.dart';
import '../models/set_child.dart';
import '../models/workout.dart';

/// The main element of `ExerciseDetailScreen`: the last session of this
/// exercise, set by set, in large type.
///
/// With a [workout] it covers only that workout ("LAST TIME · IN PUSH");
/// without one it covers every log ("LAST TIME · ALL WORKOUTS") and names the
/// workout the values came from. With no matching log it becomes an outlined
/// empty state: "No logs in Upper yet" plus the last session elsewhere, or
/// "Not logged yet" plus the starting sets.
class LastSessionCard extends StatelessWidget {
  final List<ExerciseLog> logs;
  final Workout? workout;
  final Map<String, Workout> workoutsById;

  /// The exercise's set template, shown in the never-logged state.
  final List<SetChild> startingSets;

  /// Tapping the card opens its log (for editing). Null = not tappable.
  final ValueChanged<ExerciseLog>? onTapLog;

  /// Defaults to `DateTime.now()`; fixed in tests.
  final DateTime? now;

  /// Sets shown before collapsing into "+N more".
  static const maxSets = 6;

  const LastSessionCard({
    super.key,
    required this.logs,
    required this.workout,
    required this.workoutsById,
    this.startingSets = const [],
    this.onTapLog,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final w = workout;
    final stats = computeExerciseStats(
        logs, w == null ? WorkoutFilter.all : WorkoutFilter.workout(w.id));
    final last = stats.last;
    if (last == null) return _empty(context, stats);
    return _hero(context, stats, last);
  }

  String _dateLine(ExerciseLog log) {
    final today = now ?? DateTime.now();
    final fmt = log.date.year == today.year
        ? DateFormat('EEE d MMM')
        : DateFormat('EEE d MMM yyyy');
    return '${fmt.format(log.date)} · ${relativeDay(log.date, today)}';
  }

  Widget _eyebrow(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Text(
      text.toUpperCase(),
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _hero(BuildContext context, ExerciseStats stats, ExerciseLog last) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final w = workout;
    final lastWorkout = w == null ? workoutLabel(last, workoutsById) : null;
    final shown = last.sets.take(maxSets).toList();
    final hidden = last.sets.length - shown.length;

    final best = stats.bestSet!;
    final bestWhere =
        w == null ? workoutLabel(stats.bestLog!, workoutsById) : null;
    final statLine = 'Best ${formatSet(best)}'
        '${bestWhere == null ? '' : ' in $bestWhere'}'
        ' · ${stats.count} time${stats.count == 1 ? '' : 's'} logged';

    return Card.filled(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapLog == null ? null : () => onTapLog!(last),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _eyebrow(context,
                  'Last time · ${w == null ? 'All workouts' : 'In ${w.name}'}'),
              const SizedBox(height: 4),
              Text(
                _dateLine(last) +
                    (lastWorkout == null ? '' : ' · $lastWorkout'),
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
              const SizedBox(height: 12),
              if (last.sets.isEmpty)
                Text('No sets recorded.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
              for (final (i, s) in shown.indexed)
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Text('Set ${i + 1}',
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: muted)),
                      const Spacer(),
                      Text(
                        formatSet(s),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              if (hidden > 0)
                Text('+$hidden more',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              const Divider(height: 25),
              Text(statLine,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context, ExerciseStats stats) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final w = workout;
    final elsewhere = stats.lastElsewhere;
    final elsewhereName =
        elsewhere == null ? null : workoutLabel(elsewhere, workoutsById);

    return Card.outlined(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _eyebrow(context, w == null ? 'All workouts' : 'In ${w.name}'),
            const SizedBox(height: 4),
            Text(
              w == null ? 'Not logged yet' : 'No logs in ${w.name} yet',
              style: theme.textTheme.titleMedium,
            ),
            if (elsewhere != null) ...[
              const Divider(height: 33),
              Text(
                '${elsewhereName == null ? 'Last time' : 'Last time in $elsewhereName'}'
                ' · ${_dateLine(elsewhere)}',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 4),
              for (final (i, s) in elsewhere.sets.take(maxSets).indexed)
                SizedBox(
                  height: 32,
                  child: Row(
                    children: [
                      Text('Set ${i + 1}',
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: muted)),
                      const Spacer(),
                      Text(formatSet(s), style: theme.textTheme.bodyLarge),
                    ],
                  ),
                ),
            ] else ...[
              const SizedBox(height: 4),
              Text('Tap Log to record your first session.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
              if (startingSets.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Starts from: ${formatSets(startingSets)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
