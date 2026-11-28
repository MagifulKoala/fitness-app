import 'package:flutter_test/flutter_test.dart';
import 'package:workout_app/models/measurement_entry.dart';
import 'package:workout_app/screens/progress/measurement_progress_screen.dart';
import 'package:workout_app/widgets/chart_filter_bar.dart';

MeasurementEntry _entry(DateTime date, double value) => MeasurementEntry(
    id: '$date', measurementId: 'm', value: value, unit: 'kg', date: date);

void main() {
  group('aggregateEntries', () {
    final entries = [
      _entry(DateTime(2026, 1, 1), 80),
      _entry(DateTime(2026, 1, 15), 82),
      _entry(DateTime(2026, 2, 1), 79),
    ];

    test('raw keeps every entry', () {
      expect(aggregateEntries(entries, ChartGranularity.raw), hasLength(3));
    });

    test('month averages values', () {
      final points = aggregateEntries(entries, ChartGranularity.month);
      expect(points, hasLength(2));
      expect(points.first.value, 81);
      expect(points.first.unit, 'kg');
    });
  });
}
