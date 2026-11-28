import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_app/app_repositories.dart';
import 'package:workout_app/core/exercise_stats.dart';
import 'package:workout_app/models/exercise.dart';
import 'package:workout_app/models/exercise_log.dart';
import 'package:workout_app/models/set_child.dart';
import 'package:workout_app/models/set_template.dart';
import 'package:workout_app/models/workout.dart';
import 'package:workout_app/screens/progress/exercise_progress_screen.dart';
import 'package:workout_app/widgets/exercise_log_detail_sheet.dart';
import 'package:workout_app/widgets/log_card.dart';

import 'helpers/test_db.dart';

var _setIds = 0;

// Set ids are primary keys in the DB, so every set gets its own.
SetChild _set(int reps, double weight) =>
    SetChild(id: 's${_setIds++}', reps: reps, weight: weight, unit: 'kg');

ExerciseLog _log(String id, DateTime date, List<SetChild> sets,
        {String? workoutId, String? workoutName, String? notes}) =>
    ExerciseLog(
      id: id,
      exerciseId: 'e',
      date: date,
      sets: sets,
      notes: notes,
      workoutId: workoutId,
      workoutName: workoutName,
    );

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Lets real (FFI) SQLite futures complete, then rebuilds. Waits out the
/// loading spinner first (it animates forever, so pumpAndSettle would hang).
Future<void> _settleDb(WidgetTester tester) async {
  for (var i = 0; i < 50; i++) {
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  final monday = DateTime(2026, 11, 23);
  final first = _log('f', DateTime(2026, 9, 3), [_set(12, 48), _set(12, 48)]);
  final last = _log('l', monday, [_set(13, 56), _set(13, 56), _set(9, 56)],
      workoutId: 'push', workoutName: 'Push', notes: 'Last set to failure.');

  group('LogCard', () {
    testWidgets('day, weekday, short sets, totals, optional workout',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(_app(Column(children: [
        LogCard(log: last, workoutName: 'Push', onTap: () => tapped = true),
        LogCard(log: first),
      ])));
      expect(find.text('23'), findsOneWidget);
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('13/13/9 @ 56 kg'), findsOneWidget);
      expect(find.text('Push · 3 sets · 35 reps'), findsOneWidget);
      expect(find.text('2 sets · 24 reps'), findsOneWidget,
          reason: 'no workout name when none is given');
      await tester.tap(find.text('13/13/9 @ 56 kg'));
      expect(tapped, isTrue);
    });
  });

  group('PeriodSpanStrip', () {
    testWidgets('first and last side by side', (tester) async {
      await tester.pumpWidget(_app(PeriodSpanStrip(
          first: first,
          last: last,
          caption: '23 sessions in this period',
          now: DateTime(2026, 11, 28))));
      expect(find.text('FIRST · 3 SEP'), findsOneWidget);
      expect(find.text('2 × 12 @ 48 kg'), findsOneWidget);
      expect(find.text('LAST · 23 NOV'), findsOneWidget);
      expect(find.text('13/13/9 @ 56 kg'), findsOneWidget);
      expect(find.text('23 sessions in this period'), findsOneWidget);
    });

    testWidgets('a single session is shown once', (tester) async {
      await tester.pumpWidget(_app(PeriodSpanStrip(
          first: last, last: last, caption: '1 session in this period')));
      expect(find.text('ONLY SESSION · 23 NOV'), findsOneWidget);
      expect(find.text('13/13/9 @ 56 kg'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward), findsNothing);
    });

    testWidgets('dates from another year show the year', (tester) async {
      await tester.pumpWidget(_app(PeriodSpanStrip(
          first: first,
          last: last,
          caption: '',
          now: DateTime(2027, 1, 5))));
      expect(find.text('FIRST · 3 SEP 2026'), findsOneWidget);
    });
  });

  group('ExerciseLogDetailSheet', () {
    testWidgets('sets one per row, totals, notes, actions', (tester) async {
      var edited = false, deleted = false;
      await tester.pumpWidget(_app(ExerciseLogDetailSheet(
        log: last,
        workoutName: 'Push',
        now: DateTime(2026, 11, 28),
        onEdit: () => edited = true,
        onDelete: () => deleted = true,
      )));
      expect(find.text('PUSH · 5 DAYS AGO'), findsOneWidget);
      expect(find.text('Monday 23 November 2026'), findsOneWidget);
      expect(find.text('Set 3'), findsOneWidget);
      expect(find.text('13 × 56 kg'), findsNWidgets(2));
      expect(find.text('9 × 56 kg'), findsOneWidget);
      expect(find.text('3 sets · 35 reps · 1,960 volume'), findsOneWidget);
      expect(find.text('Last set to failure.'), findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.tap(find.text('Delete'));
      expect(edited && deleted, isTrue);
    });
  });

  group('ExerciseProgressScreen', () {
    useInMemoryDatabase();

    const exercise = Exercise(
      id: 'e',
      name: 'Bench Press',
      aliases: [],
      setTemplate: SetTemplate(id: 't-e', sets: []),
      links: [],
    );
    const push = Workout(id: 'push', name: 'Push', exerciseIds: ['e']);
    const upper = Workout(id: 'upper', name: 'Upper', exerciseIds: ['e']);

    Future<AppRepositories> seed(WidgetTester tester) async {
      final repos = testRepositories();
      await tester.runAsync(() async {
        await repos.exerciseRepo.insert(exercise);
        await repos.workoutRepo.insert(push);
        await repos.workoutRepo.insert(upper);
        for (final l in [
          first,
          _log('u', DateTime(2026, 11, 21), [_set(6, 65)],
              workoutId: 'upper', workoutName: 'Upper'),
          _log('p', DateTime(2026, 11, 19), [_set(12, 56)],
              workoutId: 'push', workoutName: 'Push'),
          last,
        ]) {
          await repos.exerciseLogRepo.insert(l);
        }
      });
      return repos;
    }

    Future<void> open(WidgetTester tester, AppRepositories repos,
        {WorkoutFilter filter = WorkoutFilter.all}) async {
      await tester.pumpWidget(AppRepositories(
        exerciseRepo: repos.exerciseRepo,
        exerciseLogRepo: repos.exerciseLogRepo,
        workoutRepo: repos.workoutRepo,
        planRepo: repos.planRepo,
        sessionRepo: repos.sessionRepo,
        measurementRepo: repos.measurementRepo,
        child: MaterialApp(
          home: ExerciseProgressScreen(
            exercise: exercise,
            logRepo: repos.exerciseLogRepo,
            initialWorkoutFilter: filter,
          ),
        ),
      ));
      await _settleDb(tester);
    }

    Future<void> drainSqfliteTimer(WidgetTester tester) async {
      await _settleDb(tester);
      await tester.pump(const Duration(seconds: 11));
    }

    testWidgets('all workouts: no chart, strip, month groups, workout names',
        (tester) async {
      final repos = await seed(tester);
      await open(tester, repos);

      expect(find.text('Graph'), findsNothing);
      expect(find.text('FIRST · 3 SEP'), findsOneWidget);
      expect(find.text('LAST · 23 NOV'), findsOneWidget);
      expect(find.text('4 sessions in this period · 2 workouts'),
          findsOneWidget, reason: 'untagged logs are not a workout');
      expect(find.text('3 sessions'), findsOneWidget, reason: 'November');
      expect(find.text('1 session'), findsOneWidget, reason: 'September');
      expect(find.text('Upper · 1 set · 6 reps'), findsOneWidget);
      expect(find.text('No workout · 2 sets · 24 reps'), findsOneWidget);
      await drainSqfliteTimer(tester);
    });

    testWidgets('one workout: only its sessions, no workout names',
        (tester) async {
      final repos = await seed(tester);
      await open(tester, repos, filter: const WorkoutFilter.workout('push'));

      expect(find.text('2 sessions in this period'), findsOneWidget);
      expect(find.text('1 set · 12 reps'), findsOneWidget);
      expect(find.text('1 × 6 @ 65 kg'), findsNothing);
      expect(find.textContaining('Upper ·'), findsNothing);
      await drainSqfliteTimer(tester);
    });

    testWidgets('empty period points at the last session', (tester) async {
      final repos = await seed(tester);
      await open(tester, repos, filter: const WorkoutFilter.workout('push'));
      await tester.tap(find.text('Day'));
      await tester.pumpAndSettle();

      expect(find.text('No Push sessions in this period'), findsOneWidget);
      expect(find.text('Last one was Mon 23 Nov. Try a longer period.'),
          findsOneWidget);
      await drainSqfliteTimer(tester);
    });

    testWidgets('tap a card, delete it from the detail sheet', (tester) async {
      final repos = await seed(tester);
      await open(tester, repos);

      await tester.tap(find.text('1 × 6 @ 65 kg'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday 21 November 2026'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
      await _settleDb(tester);
      await _settleDb(tester);

      expect(find.text('1 × 6 @ 65 kg'), findsNothing);
      expect(find.text('3 sessions in this period'), findsOneWidget,
          reason: 'only Push is left besides the untagged log');
      await drainSqfliteTimer(tester);
    });
  });
}
