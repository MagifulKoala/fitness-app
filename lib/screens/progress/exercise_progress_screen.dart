import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app_repositories.dart';
import '../../core/exercise_stats.dart';
import '../../models/exercise.dart';
import '../../models/exercise_log.dart';
import '../../models/workout.dart';
import '../../repositories/exercise_log_repository.dart';
import '../../repositories/workout_repository.dart';
import '../../widgets/chart_filter_bar.dart';
import '../../widgets/exercise_log_detail_sheet.dart';
import '../../widgets/log_card.dart';

/// One exercise's history as log cards: workout + period filters, the first
/// and last session in the period, then every session grouped by month. Tap a
/// card for its detail sheet. No chart on purpose: one number per session
/// can't show how the sets changed (3 × 12 → 13/13/9 at the same weight).
class ExerciseProgressScreen extends StatefulWidget {
  final Exercise exercise;
  final ExerciseLogRepository logRepo;

  /// Workout selected when the screen opens: All workouts from the Progress
  /// tab, a specific workout from the stats card's "See progress".
  final WorkoutFilter initialWorkoutFilter;

  const ExerciseProgressScreen({
    super.key,
    required this.exercise,
    required this.logRepo,
    this.initialWorkoutFilter = WorkoutFilter.all,
  });

  @override
  State<ExerciseProgressScreen> createState() =>
      _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  List<ExerciseLog> _logs = [];
  Map<String, Workout> _workoutsById = {};
  WorkoutRepository? _workoutRepo;
  bool _loading = true;
  ChartFilter _filter = ChartFilter.all;
  late WorkoutFilter _workoutFilter;
  DateTime _customFrom = DateTime.now().subtract(const Duration(days: 29));
  DateTime _customTo = DateTime.now();

  @override
  void initState() {
    super.initState();
    _workoutFilter = widget.initialWorkoutFilter;
    final now = DateTime.now();
    _customTo = DateTime(now.year, now.month, now.day);
    _customFrom = _customTo.subtract(const Duration(days: 29));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_workoutRepo == null) {
      _workoutRepo = AppRepositories.of(context).workoutRepo;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final logs = await widget.logRepo.getByExerciseId(widget.exercise.id);
    final workouts = await _workoutRepo!.getAll();
    if (!mounted) return;
    setState(() {
      _logs = logs.reversed.toList(); // ASC: oldest first
      _workoutsById = {for (final w in workouts) w.id: w};
      _loading = false;
    });
  }

  String? _workoutLabel(ExerciseLog l) => workoutLabel(l, _workoutsById);

  List<ExerciseLog> get _filteredLogs {
    final byWorkout = _logs.where(_workoutFilter.matches).toList();
    if (_filter == ChartFilter.all) return byWorkout;
    final start = windowStart(_filter, _customFrom);
    final end = windowEnd(_filter, _customTo);
    return byWorkout.where((l) {
      final d = DateTime(l.date.year, l.date.month, l.date.day);
      return !d.isBefore(start) && !d.isAfter(end);
    }).toList();
  }

  void _openLog(ExerciseLog log) {
    showExerciseLogDetailSheet(
      context,
      log: log,
      workoutsById: _workoutsById,
      logRepo: widget.logRepo,
      onChanged: _load,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.exercise.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.only(
                  bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                if (_logs.isNotEmpty) _buildWorkoutDropdown(),
                ChartFilterBar(
                  selected: _filter,
                  customFrom: _customFrom,
                  customTo: _customTo,
                  onFilterChanged: (f) => setState(() => _filter = f),
                  onFromChanged: (d) => setState(() => _customFrom = d),
                  onToChanged: (d) => setState(() => _customTo = d),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildLogList(),
                ),
              ],
            ),
    );
  }

  Widget _buildLogList() {
    final theme = Theme.of(context);
    if (_logs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 48),
        child: Center(
          child: Text('No logs yet. Log this exercise to see it here.',
              style: theme.textTheme.bodyMedium),
        ),
      );
    }
    final logs = _filteredLogs;
    if (logs.isEmpty) return _buildEmptyPeriod();

    final newestFirst = recentLogs(logs, WorkoutFilter.all);
    final showWorkout = _workoutFilter.isAll;
    // Real workouts only: untagged logs are not a workout.
    final workouts = {
      for (final l in logs)
        if (l.workoutId != null) l.workoutId,
    };
    final caption = '${logs.length} session${logs.length == 1 ? '' : 's'}'
        ' in this period'
        '${showWorkout && workouts.length > 1 ? ' · ${workouts.length} workouts' : ''}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        PeriodSpanStrip(
          first: newestFirst.last,
          last: newestFirst.first,
          caption: caption,
        ),
        for (final m in logsByMonth(logs)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat(m.month.year == DateTime.now().year
                            ? 'MMMM'
                            : 'MMMM yyyy')
                        .format(m.month),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Text(
                  '${m.logs.length} session${m.logs.length == 1 ? '' : 's'}',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          for (final (i, l) in m.logs.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            LogCard(
              log: l,
              workoutName:
                  showWorkout ? (_workoutLabel(l) ?? 'No workout') : null,
              onTap: () => _openLog(l),
            ),
          ],
        ],
      ],
    );
  }

  /// No session in the selected period: say so, point at the last session in
  /// this workout (if any) and suggest a longer period.
  Widget _buildEmptyPeriod() {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final f = _workoutFilter;
    final name = f.isAll
        ? null
        : f.workoutId == null
            ? 'untagged'
            : _workoutsById[f.workoutId]?.name ?? 'workout';
    final inWorkout = recentLogs(_logs, f);
    final last = inWorkout.isEmpty ? null : inWorkout.first;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.calendar_today_outlined, size: 32, color: muted),
          const SizedBox(height: 8),
          Text(
            name == null
                ? 'No sessions in this period'
                : 'No $name sessions in this period',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            last == null
                ? 'Try another workout.'
                : 'Last one was ${DateFormat('EEE d MMM').format(last.date)}. '
                    'Try a longer period.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  /// "Workout: [All workouts ▾]" — only workouts this exercise was logged in.
  Widget _buildWorkoutDropdown() {
    final options = workoutFilterOptions(_logs, _workoutsById);
    // Opened pre-filtered on a workout with no logs (or its last log was just
    // deleted): keep it selectable so the dropdown has a matching item.
    if (!options.any((o) => o.filter == _workoutFilter)) {
      options.add(WorkoutFilterOption(
        filter: _workoutFilter,
        label: _workoutFilter.workoutId == null
            ? 'No workout'
            : _workoutsById[_workoutFilter.workoutId]?.name ?? 'Workout',
        count: 0,
      ));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: DropdownButtonFormField<WorkoutFilter>(
        key: ValueKey(_workoutFilter),
        initialValue: _workoutFilter,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Workout',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        items: [
          for (final o in options)
            DropdownMenuItem(
              value: o.filter,
              child: Text(
                '${o.label}${o.deleted ? ' (deleted)' : ''} · ${o.count}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (f) {
          if (f != null) setState(() => _workoutFilter = f);
        },
      ),
    );
  }
}
