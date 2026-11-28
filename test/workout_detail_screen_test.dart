import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_app/app_repositories.dart';
import 'package:workout_app/models/exercise.dart';
import 'package:workout_app/models/set_template.dart';
import 'package:workout_app/models/workout.dart';
import 'package:workout_app/screens/workouts/workout_detail_screen.dart';

import 'helpers/test_db.dart';

/// Lets real (FFI) SQLite futures complete, then rebuilds.
Future<void> settleDb(WidgetTester tester) async {
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

void main() {
  useInMemoryDatabase();

  // Regression: the workout screen used to hand its first-loaded copy of an
  // exercise to the exercise screen, so edits vanished on reopen until the
  // user backed out to the workout list.
  testWidgets('reopening an exercise after an edit shows the edit',
      (tester) async {
    final base = testRepositories();
    const workout = Workout(id: 'w', name: 'Push', exerciseIds: ['e']);
    await tester.runAsync(() async {
      await base.exerciseRepo.insert(const Exercise(
        id: 'e',
        name: 'Bench Press',
        aliases: [],
        notes: 'old notes',
        setTemplate: SetTemplate(id: 't-e', sets: []),
        links: [],
      ));
      await base.workoutRepo.insert(workout);
    });

    await tester.pumpWidget(AppRepositories(
      exerciseRepo: base.exerciseRepo,
      exerciseLogRepo: base.exerciseLogRepo,
      workoutRepo: base.workoutRepo,
      planRepo: base.planRepo,
      sessionRepo: base.sessionRepo,
      measurementRepo: base.measurementRepo,
      child: MaterialApp(
        home: WorkoutDetailScreen(
            workout: workout, workoutRepo: base.workoutRepo),
      ),
    ));
    await settleDb(tester);

    // Open the exercise, edit it (as the form would), go back.
    await tester.tap(find.text('Bench Press'));
    await settleDb(tester);
    expect(find.text('old notes'), findsOneWidget);
    await tester.runAsync(() async {
      final ex = (await base.exerciseRepo.getById('e'))!;
      await base.exerciseRepo.update(ex.copyWith(notes: 'new notes'));
    });
    await tester.pageBack();
    await settleDb(tester);

    // Reopen it from the same workout screen.
    await tester.tap(find.text('Bench Press'));
    await settleDb(tester);
    expect(find.text('new notes'), findsOneWidget);
    expect(find.text('old notes'), findsNothing);

    // sqflite starts a 10 s lock-warning timer on the fake clock; let it fire.
    await settleDb(tester);
    await tester.pump(const Duration(seconds: 11));
  });
}
