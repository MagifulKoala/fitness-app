import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/exercise_log.dart';
import '../models/set_child.dart';
import '../models/workout.dart';
import '../repositories/exercise_log_repository.dart';
import 'date_picker_field.dart';
import 'set_row_widget.dart';

/// Opens [ExerciseLogEditSheet] as a modal bottom sheet.
Future<void> showExerciseLogEditSheet(
  BuildContext context, {
  required ExerciseLog log,
  required Map<String, Workout> workoutsById,
  required ExerciseLogRepository logRepo,
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => ExerciseLogEditSheet(
      log: log,
      workoutsById: workoutsById,
      logRepo: logRepo,
      onSaved: onChanged,
      onDeleted: onChanged,
    ),
  );
}

/// Edit or delete one exercise log: date, workout, sets, notes.
/// Used by the progress screen and the exercise screen's history.
class ExerciseLogEditSheet extends StatefulWidget {
  final ExerciseLog log;
  final Map<String, Workout> workoutsById;
  final ExerciseLogRepository logRepo;
  final VoidCallback onSaved;
  final VoidCallback onDeleted;

  const ExerciseLogEditSheet({
    super.key,
    required this.log,
    required this.workoutsById,
    required this.logRepo,
    required this.onSaved,
    required this.onDeleted,
  });

  @override
  State<ExerciseLogEditSheet> createState() => _ExerciseLogEditSheetState();
}

class _ExerciseLogEditSheetState extends State<ExerciseLogEditSheet> {
  final _uuid = const Uuid();
  late DateTime _date;
  late List<SetChild> _sets;
  late TextEditingController _notesCtrl;
  late String? _workoutId;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _workoutId = widget.log.workoutId;
    _date = widget.log.date;
    _sets = widget.log.sets
        .map((s) =>
            SetChild(id: s.id, reps: s.reps, weight: s.weight, unit: s.unit))
        .toList();
    _notesCtrl = TextEditingController(text: widget.log.notes ?? '');
    _notesCtrl.addListener(() => setState(() => _dirty = true));
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final id = _workoutId;
    final updated = ExerciseLog(
      id: widget.log.id,
      exerciseId: widget.log.exerciseId,
      date: _date,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      sets: _sets,
      workoutId: id,
      // Current name while the workout exists; a deleted one keeps its
      // stored name.
      workoutName: id == null
          ? null
          : widget.workoutsById[id]?.name ??
              (id == widget.log.workoutId ? widget.log.workoutName : null),
    );
    try {
      await widget.logRepo.update(updated);
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Successfully saved'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'))
          ],
        ),
      );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onSaved();
    } catch (_) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Save failed'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'))
          ],
        ),
      );
    }
  }

  /// Lets a mis-tagged or untagged (pre-v5) log be moved to another workout.
  Widget _buildWorkoutField() {
    final workouts = widget.workoutsById.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final original = widget.log.workoutId;
    final originalDeleted =
        original != null && !widget.workoutsById.containsKey(original);
    return DropdownButtonFormField<String?>(
      initialValue: _workoutId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Workout'),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('No workout')),
        for (final w in workouts)
          DropdownMenuItem<String?>(
              value: w.id,
              child: Text(w.name, overflow: TextOverflow.ellipsis)),
        if (originalDeleted)
          DropdownMenuItem<String?>(
            value: original,
            child: Text(
                '${widget.log.workoutName ?? 'Deleted workout'} (deleted)',
                overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() {
        _workoutId = v;
        _dirty = true;
      }),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yes')),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await widget.logRepo.delete(widget.log.id);
      if (!mounted) return;
      Navigator.pop(context);
      widget.onDeleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).viewPadding.bottom +
            16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Edit Log',
                    style: Theme.of(context).textTheme.titleLarge),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  tooltip: 'Delete',
                  onPressed: _confirmDelete,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildWorkoutField(),
            const SizedBox(height: 12),
            DatePickerField(
              date: _date,
              onChanged: (d) => setState(() {
                _date = d;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              decoration:
                  const InputDecoration(labelText: 'Notes (optional)'),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Sets',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                  onPressed: () => setState(() {
                    _dirty = true;
                    _sets.add(SetChild(
                      id: _uuid.v4(),
                      reps: _sets.isNotEmpty ? _sets.last.reps : 10,
                      weight: _sets.isNotEmpty ? _sets.last.weight : 20,
                      unit: _sets.isNotEmpty ? _sets.last.unit : 'kg',
                    ));
                  }),
                ),
              ],
            ),
            ..._sets.asMap().entries.map((e) {
              final idx = e.key;
              return SetRowWidget(
                key: ValueKey(e.value.id),
                set: e.value,
                onChanged: (updated) =>
                    setState(() {
                      _sets[idx] = updated;
                      _dirty = true;
                    }),
                onDelete: () =>
                    setState(() {
                      _sets.removeAt(idx);
                      _dirty = true;
                    }),
              );
            }),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _dirty ? _save : null,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
