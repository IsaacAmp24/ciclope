import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../common.dart';
import 'course_picker.dart';

class TaskFormScreen extends ConsumerStatefulWidget {
  const TaskFormScreen({
    super.key,
    this.existing,
    this.initialCourseId,
    this.initialDay,
  });
  final Task? existing;
  final int? initialCourseId;
  final DateTime? initialDay;

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Task? t = widget.existing;
  late final _title = TextEditingController(text: t?.title ?? '');
  late final _description = TextEditingController(text: t?.description ?? '');
  late int? _courseId = t?.courseId ?? widget.initialCourseId;
  late DateTime? _due =
      t?.due ??
      (widget.initialDay == null
          ? null
          : DateTime(
              widget.initialDay!.year,
              widget.initialDay!.month,
              widget.initialDay!.day,
              23,
              59,
            ));
  late TaskPriority _priority = t?.priority ?? TaskPriority.media;
  late TaskStatus _status = t?.status ?? TaskStatus.pendiente;
  late bool _group = t?.isGroupWork ?? false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final id = await db.saveTask(
      TasksCompanion(
        id: t == null ? const Value.absent() : Value(t!.id),
        title: Value(_title.text.trim()),
        courseId: Value(_courseId),
        due: Value(_due),
        priority: Value(_priority),
        description: Value(_description.text.trim()),
        isGroupWork: Value(_group),
      ),
    );
    if (t == null || t!.status != _status) await db.setTaskStatus(id, _status);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t == null ? 'Nueva tarea' : 'Editar tarea'),
        actions: [
          if (t != null)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: '¿Eliminar ${t!.title}?',
                  message: 'No se puede deshacer.',
                );
                if (!ok) return;
                await ref.read(databaseProvider).deleteTask(t!.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          SaveAction(onPressed: _save),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              autofocus: t == null,
              decoration: const InputDecoration(
                labelText: 'Actividad',
                hintText: 'Informe académico',
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Escribe qué hay que hacer'
                  : null,
            ),
            const SizedBox(height: 12),
            CoursePicker(
              value: _courseId,
              onChanged: (v) => setState(() => _courseId = v),
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: const Text('Fecha y hora de entrega'),
              subtitle: Text(
                _due == null
                    ? 'Sin fecha'
                    : '${fmtDate(_due)} · ${fmtTime(_due!)}',
              ),
              trailing: _due == null
                  ? null
                  : IconButton(
                      tooltip: 'Quitar fecha',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _due = null),
                    ),
              onTap: () async {
                final d = await pickDate(context, _due);
                if (d == null || !context.mounted) return;
                final time = await pickTime(
                  context,
                  _due == null
                      ? const TimeOfDay(hour: 23, minute: 59)
                      : TimeOfDay.fromDateTime(_due!),
                );
                setState(
                  () => _due = withTime(
                    d,
                    time ?? const TimeOfDay(hour: 23, minute: 59),
                  ),
                );
              },
            ),
            const SectionHeader('Prioridad'),
            // Sin la palomita, como los demás selectores: el relleno ya marca
            // la opción y así "Pendiente" entra en pantallas angostas.
            SegmentedButton<TaskPriority>(
              showSelectedIcon: false,
              segments: [
                for (final p in TaskPriority.values)
                  ButtonSegment(value: p, label: Text(p.label)),
              ],
              selected: {_priority},
              onSelectionChanged: (v) => setState(() => _priority = v.first),
            ),
            const SectionHeader('Estado'),
            SegmentedButton<TaskStatus>(
              showSelectedIcon: false,
              segments: [
                for (final s in TaskStatus.values)
                  ButtonSegment(
                    value: s,
                    label: Text(s.label, maxLines: 1, softWrap: false),
                  ),
              ],
              selected: {_status},
              onSelectionChanged: (v) => setState(() => _status = v.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Trabajo grupal'),
              value: _group,
              onChanged: (v) => setState(() => _group = v),
            ),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
                hintText: 'Pautas, quiénes integran el grupo…',
              ),
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
    );
  }
}
