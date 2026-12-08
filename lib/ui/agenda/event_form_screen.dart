import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../common.dart';
import '../study/pomodoro_screen.dart';
import 'course_picker.dart';

/// Crear o editar un evento: examen, exposición, reunión, estudio…
class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({
    super.key,
    this.existing,
    this.initialDay,
    this.initialKind = EventKind.examen,
    this.initialCourseId,
  });

  final Event? existing;
  final DateTime? initialDay;
  final EventKind initialKind;
  final int? initialCourseId;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Event? e = widget.existing;
  late final _title = TextEditingController(text: e?.title ?? '');
  late final _place = TextEditingController(text: e?.place ?? '');
  late final _notes = TextEditingController(text: e?.notes ?? '');
  late EventKind _kind = e?.kind ?? widget.initialKind;
  late int? _courseId = e?.courseId ?? widget.initialCourseId;
  late DateTime _day = e?.start ?? widget.initialDay ?? DateTime.now();
  late TimeOfDay _start = e == null
      ? const TimeOfDay(hour: 10, minute: 0)
      : TimeOfDay.fromDateTime(e!.start);
  late TimeOfDay? _end = e?.end == null
      ? null
      : TimeOfDay.fromDateTime(e!.end!);
  late bool _allDay = e?.allDay ?? (widget.initialKind == EventKind.matricula);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final start = _allDay
        ? DateTime(_day.year, _day.month, _day.day)
        : withTime(_day, _start);
    final end = _allDay || _end == null ? null : withTime(_day, _end!);
    if (end != null && !end.isAfter(start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La hora de fin debe ser después del inicio.'),
        ),
      );
      return;
    }
    await ref
        .read(databaseProvider)
        .saveEvent(
          EventsCompanion(
            id: e == null ? const Value.absent() : Value(e!.id),
            title: Value(
              _title.text.trim().isEmpty ? _kind.label : _title.text.trim(),
            ),
            kind: Value(_kind),
            courseId: Value(_courseId),
            start: Value(start),
            end: Value(end),
            allDay: Value(_allDay),
            place: Value(_place.text.trim()),
            notes: Value(_notes.text.trim()),
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? 'Nuevo evento' : 'Editar evento'),
        actions: [
          if (e != null)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: '¿Eliminar ${e!.title}?',
                  message: 'Se quitará de tu agenda y de tus recordatorios.',
                );
                if (!ok) return;
                await ref.read(databaseProvider).deleteEvent(e!.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          TextButton(onPressed: _save, child: const Text('Guardar')),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (e != null && _kind == EventKind.estudio) ...[
              FilledButton.icon(
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Empezar a estudiar'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => openPomodoro(context, courseId: _courseId),
              ),
              const SizedBox(height: 16),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in EventKind.values)
                  ChoiceChip(
                    label: Text(k.label),
                    selected: k == _kind,
                    onSelected: (_) => setState(() {
                      _kind = k;
                      if (k == EventKind.matricula) _allDay = true;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              decoration: InputDecoration(
                labelText: 'Título',
                hintText: _kind == EventKind.estudio
                    ? 'Repasar el tema 5'
                    : _kind.label,
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            CoursePicker(
              value: _courseId,
              onChanged: (v) => setState(() => _courseId = v),
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Fecha'),
              subtitle: Text(fmtDate(_day)),
              onTap: () async {
                final d = await pickDate(context, _day);
                if (d != null) setState(() => _day = d);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Todo el día'),
              value: _allDay,
              onChanged: (v) => setState(() => _allDay = v),
            ),
            if (!_allDay) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: const Text('Empieza'),
                subtitle: Text(fmtTime(withTime(now, _start))),
                onTap: () async {
                  final t = await pickTime(context, _start);
                  if (t != null) setState(() => _start = t);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_outlined),
                title: const Text('Termina (opcional)'),
                subtitle: Text(
                  _end == null
                      ? 'Sin hora de fin'
                      : fmtTime(withTime(now, _end!)),
                ),
                trailing: _end == null
                    ? null
                    : IconButton(
                        tooltip: 'Quitar hora de fin',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _end = null),
                      ),
                onTap: () async {
                  final t = await pickTime(
                    context,
                    _end ??
                        TimeOfDay(
                          hour: (_start.hour + 2) % 24,
                          minute: _start.minute,
                        ),
                  );
                  if (t != null) setState(() => _end = t);
                },
              ),
            ],
            const SizedBox(height: 8),
            TextFormField(
              controller: _place,
              decoration: const InputDecoration(
                labelText: 'Lugar (opcional)',
                hintText: 'Aula B-204, Zoom…',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: 'Notas (opcional)',
                hintText: 'Temas que entran, qué llevar…',
              ),
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      ),
    );
  }
}
