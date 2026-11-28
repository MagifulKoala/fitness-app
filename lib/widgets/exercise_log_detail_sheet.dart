import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/exercise_stats.dart';
import '../models/exercise_log.dart';
import '../models/workout.dart';
import '../repositories/exercise_log_repository.dart';
import 'exercise_log_edit_sheet.dart';

/// Opens [ExerciseLogDetailSheet] for [log]. Edit swaps it for the edit sheet;
/// Delete asks first. [onChanged] runs after an edit or delete.
Future<void> showExerciseLogDetailSheet(
  BuildContext context, {
  required ExerciseLog log,
  required Map<String, Workout> workoutsById,
  required ExerciseLogRepository logRepo,
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => ExerciseLogDetailSheet(
      log: log,
      workoutName: workoutLabel(log, workoutsById),
      onEdit: () {
        Navigator.pop(sheetContext);
        showExerciseLogEditSheet(
          context,
          log: log,
          workoutsById: workoutsById,
          logRepo: logRepo,
          onChanged: onChanged,
        );
      },
      onDelete: () async {
        final confirmed = await showDialog<bool>(
          context: sheetContext,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete this session?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete')),
            ],
          ),
        );
        if (confirmed != true) return;
        await logRepo.delete(log.id);
        if (sheetContext.mounted) Navigator.pop(sheetContext);
        onChanged();
      },
    ),
  );
}

/// Read-only view of one session: workout and how long ago, the full date,
/// one large row per set, totals, notes, then Delete / Edit.
class ExerciseLogDetailSheet extends StatelessWidget {
  final ExerciseLog log;
  final String? workoutName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// Defaults to `DateTime.now()`; fixed in tests.
  final DateTime? now;

  const ExerciseLogDetailSheet({
    super.key,
    required this.log,
    required this.workoutName,
    required this.onEdit,
    required this.onDelete,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final notes = log.notes?.trim() ?? '';
    final volume = NumberFormat('#,##0.#').format(log.volume);

    return ConstrainedBox(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 16 + MediaQuery.viewPaddingOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${workoutName ?? 'No workout'} · '
                      '${relativeDay(log.date, now ?? DateTime.now())}'
                  .toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(DateFormat('EEEE d MMMM yyyy').format(log.date),
                style: theme.textTheme.headlineSmall),
            const SizedBox(height: 16),
            if (log.sets.isEmpty)
              Text('No sets recorded.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
            for (final (i, s) in log.sets.indexed)
              Container(
                height: 48,
                decoration: BoxDecoration(
                  border: Border(
                      bottom:
                          BorderSide(color: theme.colorScheme.outlineVariant)),
                ),
                child: Row(
                  children: [
                    Text('Set ${i + 1}',
                        style:
                            theme.textTheme.bodyMedium?.copyWith(color: muted)),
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
            const SizedBox(height: 12),
            Text('${setsAndReps(log.sets)} · $volume volume',
                style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Notes',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              const SizedBox(height: 2),
              Text(notes, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                  style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error),
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
