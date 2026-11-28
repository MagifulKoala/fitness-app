import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_app/core/exercise_stats.dart';
import 'package:workout_app/models/exercise.dart';
import 'package:workout_app/models/exercise_log.dart';
import 'package:workout_app/models/set_child.dart';
import 'package:workout_app/models/set_template.dart';
import 'package:workout_app/models/workout.dart';
import 'package:workout_app/widgets/exercise_history_list.dart';
import 'package:workout_app/widgets/last_session_card.dart';

SetChild _set(int reps, double weight, [String unit = 'kg']) =>
    SetChild(id: 's$reps-$weight', reps: reps, weight: weight, unit: unit);

ExerciseLog _log(
  String id,
  DateTime date,
  List<SetChild> sets, {
  String? workoutId,
  String? workoutName,
}) => ExerciseLog(
  id: id,
  exerciseId: 'e',
  date: date,
  sets: sets,
  workoutId: workoutId,
  workoutName: workoutName,
);

const _push = Workout(id: 'push', name: 'Push', exerciseIds: ['e']);
const _upper = Workout(id: 'upper', name: 'Upper', exerciseIds: ['e']);
final _workouts = {'push': _push, 'upper': _upper};

// Leg-extension style history: heavy when fresh (Upper), light after
// squats (Push), a deleted Rehab workout, and one untagged old log.
final _logs = [
  _log('old', DateTime(2026, 1, 1), [_set(10, 40)]),
  _log('u1', DateTime(2026, 2, 1), [_set(10, 80), _set(10, 80)],
      workoutId: 'upper', workoutName: 'Upper'),
  _log('p1', DateTime(2026, 3, 1), [_set(10, 20), _set(8, 22.5)],
      workoutId: 'push', workoutName: 'Push'),
  _log('r1', DateTime(2026, 4, 1), [_set(12, 5)],
      workoutId: 'rehab', workoutName: 'Rehab'),
  _log('p2', DateTime(2026, 5, 1), [_set(10, 25), _set(10, 25), _set(10, 25)],
      workoutId: 'push', workoutName: 'Old Push name'),
];

void main() {
  group('WorkoutFilter', () {
    test('all / none / one workout', () {
      expect(_logs.where(WorkoutFilter.all.matches), hasLength(5));
      expect(_logs.where(WorkoutFilter.none.matches).map((l) => l.id), ['old']);
      expect(
        _logs.where(const WorkoutFilter.workout('push').matches).map((l) => l.id),
        ['p1', 'p2'],
      );
      expect(const WorkoutFilter.workout('push'),
          const WorkoutFilter.workout('push'));
      expect(WorkoutFilter.all, isNot(WorkoutFilter.none));
    });
  });

  test('workoutLabel prefers the current name, then the stored one', () {
    expect(workoutLabel(_logs[4], _workouts), 'Push', reason: 'renamed');
    expect(workoutLabel(_logs[3], _workouts), 'Rehab', reason: 'deleted');
    expect(workoutLabel(_logs[0], _workouts), isNull);
    expect(
      workoutLabel(_log('x', DateTime(2026), [], workoutId: 'gone'), {}),
      'Deleted workout',
    );
  });

  group('workoutFilterOptions', () {
    test('All first, workouts by most recent use, No workout last', () {
      final options = workoutFilterOptions(_logs, _workouts);
      expect(options.map((o) => o.label),
          ['All workouts', 'Push', 'Rehab', 'Upper', 'No workout']);
      expect(options.map((o) => o.count), [5, 2, 1, 1, 1]);
      expect(options.firstWhere((o) => o.label == 'Rehab').deleted, isTrue);
      expect(options.firstWhere((o) => o.label == 'Push').deleted, isFalse);
      expect(options.last.filter, WorkoutFilter.none);
    });

    test('no "No workout" entry when every log is tagged; empty history', () {
      final tagged = _logs.where((l) => l.workoutId != null).toList();
      expect(workoutFilterOptions(tagged, _workouts).map((o) => o.label),
          isNot(contains('No workout')));
      final empty = workoutFilterOptions([], _workouts);
      expect(empty.single.label, 'All workouts');
      expect(empty.single.count, 0);
    });
  });

  group('computeExerciseStats', () {
    test('within one workout', () {
      final s = computeExerciseStats(_logs, const WorkoutFilter.workout('push'));
      expect(s.count, 2);
      expect(s.last!.id, 'p2');
      expect(s.bestSet!.weight, 25);
      expect(s.bestLog!.id, 'p2');
      expect(s.lastElsewhere!.id, 'r1');
    });

    test('across all workouts the best can come from another workout', () {
      final s = computeExerciseStats(_logs, WorkoutFilter.all);
      expect(s.count, 5);
      expect(s.last!.id, 'p2');
      expect(s.bestSet!.weight, 80);
      expect(s.bestLog!.workoutId, 'upper');
      expect(s.lastElsewhere, isNull);
    });

    test('first time in a workout: no stats, hint from elsewhere', () {
      final s =
          computeExerciseStats(_logs, const WorkoutFilter.workout('legs'));
      expect(s.count, 0);
      expect(s.last, isNull);
      expect(s.bestSet, isNull);
      expect(s.lastElsewhere!.id, 'p2');
    });

    test('bodyweight: best is the set with the most reps', () {
      final s = computeExerciseStats([
        _log('a', DateTime(2026, 1, 1), [_set(8, 0), _set(12, 0)]),
        _log('b', DateTime(2026, 1, 2), [_set(10, 0)]),
      ], WorkoutFilter.all);
      expect(s.isBodyweight, isTrue);
      expect(s.bestSet!.reps, 12);
    });

    test('never logged', () {
      final s = computeExerciseStats([], WorkoutFilter.all);
      expect(s.count, 0);
      expect(s.last, isNull);
      expect(s.lastElsewhere, isNull);
    });
  });

  group('startingSets', () {
    final exercise = Exercise(
      id: 'e',
      name: 'Leg Extension',
      aliases: const [],
      links: const [],
      setTemplate: SetTemplate(id: 't', sets: [_set(12, 30), _set(12, 30)]),
    );

    test('copies the last log in the workout, with fresh ids', () {
      final sets = startingSets(exercise, _logs, 'push');
      expect(sets.map((s) => (s.reps, s.weight)),
          [(10, 25.0), (10, 25.0), (10, 25.0)]);
      final previousIds = _logs[4].sets.map((s) => s.id).toSet();
      expect(sets.any((s) => previousIds.contains(s.id)), isFalse);
      expect(sets.map((s) => s.id).toSet(), hasLength(3));
    });

    test('falls back to the template: no workout, or none logged in it', () {
      for (final id in [null, 'legs']) {
        final sets = startingSets(exercise, _logs, id);
        expect(sets.map((s) => (s.reps, s.weight)), [(12, 30.0), (12, 30.0)]);
        expect(sets.first.id, isNot('s12-30.0'));
      }
    });

    test('ignores logs with no sets', () {
      final logs = [
        ..._logs,
        _log('empty', DateTime(2026, 6, 1), [], workoutId: 'push'),
      ];
      expect(startingSets(exercise, logs, 'push'), hasLength(3));
    });
  });

  group('formatSets', () {
    test('uniform, same weight, mixed, bodyweight, empty', () {
      expect(formatSets([_set(10, 25), _set(10, 25), _set(10, 25)]),
          '3 × 10 @ 25 kg');
      expect(formatSets([_set(8, 72.5), _set(8, 72.5), _set(6, 72.5)]),
          '8/8/6 @ 72.5 kg');
      expect(formatSets([_set(8, 70), _set(6, 75)]), '8×70, 6×75 kg');
      expect(formatSets([_set(12, 25, 'lbs')]), '1 × 12 @ 25 lbs');
      expect(formatSets([_set(8, 0), _set(8, 0)]), '2 × 8 (bodyweight)');
      expect(formatSets([]), 'No sets');
    });

    test('formatWeight drops a trailing .0', () {
      expect(formatWeight(70), '70');
      expect(formatWeight(72.5), '72.5');
    });
  });

  group('recentLogs', () {
    test('matching logs, newest first', () {
      expect(recentLogs(_logs, WorkoutFilter.all).map((l) => l.id),
          ['p2', 'r1', 'p1', 'u1', 'old']);
      expect(recentLogs(_logs, const WorkoutFilter.workout('push'))
          .map((l) => l.id), ['p2', 'p1']);
      expect(recentLogs(_logs, WorkoutFilter.none).map((l) => l.id), ['old']);
      expect(recentLogs(const [], WorkoutFilter.all), isEmpty);
    });

    test('two logs on one day keep their order', () {
      final day = DateTime(2026, 6, 1);
      final logs = [
        _log('a', day, [_set(5, 50)]),
        _log('b', day, [_set(5, 55)]),
      ];
      expect(recentLogs(logs, WorkoutFilter.all).map((l) => l.id), ['a', 'b']);
    });
  });

  group('logsByMonth', () {
    test('newest month first, newest log first within a month', () {
      final months = logsByMonth(_logs);
      expect(months.map((m) => m.month), [
        DateTime(2026, 5),
        DateTime(2026, 4),
        DateTime(2026, 3),
        DateTime(2026, 2),
        DateTime(2026, 1),
      ]);
      final logs = [
        _log('a', DateTime(2026, 6, 1), [_set(5, 50)]),
        _log('c', DateTime(2026, 6, 20), [_set(5, 50)]),
        _log('b', DateTime(2026, 7, 2), [_set(5, 50)]),
        _log('d', DateTime(2025, 6, 9), [_set(5, 50)]),
      ];
      final grouped = logsByMonth(logs);
      expect(grouped.map((m) => m.logs.map((l) => l.id).toList()), [
        ['b'],
        ['c', 'a'],
        ['d'],
      ], reason: 'June 2025 is not merged into June 2026');
      expect(logsByMonth(const []), isEmpty);
    });
  });

  test('setsAndReps totals and singulars', () {
    expect(setsAndReps([_set(13, 56), _set(13, 56), _set(9, 56)]),
        '3 sets · 35 reps');
    expect(setsAndReps([_set(1, 100)]), '1 set · 1 rep');
    expect(setsAndReps(const []), '0 sets · 0 reps');
  });

  test('formatSet: weighted, decimal, lbs, bodyweight', () {
    expect(formatSet(_set(8, 60)), '8 × 60 kg');
    expect(formatSet(_set(6, 62.5)), '6 × 62.5 kg');
    expect(formatSet(_set(5, 135, 'lbs')), '5 × 135 lbs');
    expect(formatSet(_set(12, 0)), '12 reps');
  });

  test('relativeDay counts calendar days', () {
    final now = DateTime(2026, 11, 28, 8);
    expect(relativeDay(DateTime(2026, 11, 28, 23), now), 'today');
    expect(relativeDay(DateTime(2026, 11, 27, 23), now), 'yesterday');
    expect(relativeDay(DateTime(2026, 11, 24), now), '4 days ago');
    expect(relativeDay(DateTime(2026, 11, 14), now), '2 weeks ago');
    expect(relativeDay(DateTime(2026, 9, 1), now), '2 months ago');
    expect(relativeDay(DateTime(2025, 11, 1), now), '1 year ago');
    expect(relativeDay(DateTime(2026, 11, 29), now), 'tomorrow');
    expect(relativeDay(DateTime(2026, 12, 1), now), 'in 3 days');
  });

  group('LastSessionCard', () {
    final now = DateTime(2026, 5, 5);
    Future<void> pump(WidgetTester tester, Widget card) => tester.pumpWidget(
          MaterialApp(home: Scaffold(body: SingleChildScrollView(child: card))),
        );

    testWidgets('in a workout: its last session, set by set', (tester) async {
      ExerciseLog? tapped;
      await pump(
        tester,
        LastSessionCard(
          logs: _logs,
          workout: _push,
          workoutsById: _workouts,
          onTapLog: (l) => tapped = l,
          now: now,
        ),
      );
      expect(find.text('LAST TIME · IN PUSH'), findsOneWidget);
      expect(find.text('Fri 1 May · 4 days ago'), findsOneWidget);
      expect(find.text('Set 3'), findsOneWidget);
      expect(find.text('10 × 25 kg'), findsNWidgets(3));
      expect(find.text('Best 10 × 25 kg · 2 times logged'), findsOneWidget);
      await tester.tap(find.text('Set 1'));
      expect(tapped?.id, 'p2');
    });

    testWidgets('all workouts names where the values came from',
        (tester) async {
      await pump(
        tester,
        LastSessionCard(
            logs: _logs, workout: null, workoutsById: _workouts, now: now),
      );
      expect(find.text('LAST TIME · ALL WORKOUTS'), findsOneWidget);
      expect(find.text('Fri 1 May · 4 days ago · Push'), findsOneWidget);
      expect(find.text('Best 10 × 80 kg in Upper · 5 times logged'),
          findsOneWidget);
    });

    testWidgets('first time in a workout shows the last session elsewhere',
        (tester) async {
      const legs = Workout(id: 'legs', name: 'Legs', exerciseIds: ['e']);
      await pump(
        tester,
        LastSessionCard(
          logs: _logs,
          workout: legs,
          workoutsById: {..._workouts, 'legs': legs},
          now: now,
        ),
      );
      expect(find.text('No logs in Legs yet'), findsOneWidget);
      expect(find.text('Last time in Push · Fri 1 May · 4 days ago'),
          findsOneWidget);
      expect(find.text('10 × 25 kg'), findsNWidgets(3));
    });

    testWidgets('never logged shows the starting sets', (tester) async {
      await pump(
        tester,
        LastSessionCard(
          logs: const [],
          workout: null,
          workoutsById: _workouts,
          startingSets: [_set(8, 60), _set(8, 60)],
          now: now,
        ),
      );
      expect(find.text('Not logged yet'), findsOneWidget);
      expect(find.text('Starts from: 2 × 8 @ 60 kg'), findsOneWidget);
    });

    testWidgets('more than 6 sets collapse into "+N more"', (tester) async {
      final big = _log('big', DateTime(2026, 5, 4),
          [for (var r = 1; r <= 8; r++) _set(r, 10)]);
      await pump(
        tester,
        LastSessionCard(
            logs: [big], workout: null, workoutsById: _workouts, now: now),
      );
      expect(find.text('Set 6'), findsOneWidget);
      expect(find.text('Set 7'), findsNothing);
      expect(find.text('+2 more'), findsOneWidget);
    });
  });

  group('ExerciseHistoryList', () {
    testWidgets('compact rows naming the workout, tap and See all',
        (tester) async {
      ExerciseLog? tapped;
      var seeAll = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExerciseHistoryList(
              logs: recentLogs(_logs, WorkoutFilter.all).skip(1).toList(),
              showWorkout: true,
              workoutsById: _workouts,
              onTapLog: (l) => tapped = l,
              onSeeAll: () => seeAll = true,
              now: DateTime(2026, 5, 5),
            ),
          ),
        ),
      ));
      expect(find.text('History'), findsOneWidget);
      expect(find.text('01/04'), findsOneWidget);
      expect(find.text('Rehab'), findsOneWidget, reason: 'deleted workout');
      expect(find.text('10×20, 8×22.5 kg'), findsOneWidget);
      expect(find.text('No workout'), findsOneWidget);
      await tester.tap(find.text('01/03'));
      expect(tapped?.id, 'p1');
      await tester.tap(find.text('See all in Progress'));
      expect(seeAll, isTrue);
    });
  });
}
