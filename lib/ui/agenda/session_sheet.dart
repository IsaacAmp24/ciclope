import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/agenda.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../common.dart';
import 'course_picker.dart';

const weekdayShort = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
const weekdayNames = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

/// Agregar o editar una clase del horario semanal.
Future<void> showSessionSheet(
  BuildContext context, {
  ClassSession? existing,
  int? courseId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => SessionSheet(existing: existing, courseId: courseId),
);

class SessionSheet extends ConsumerStatefulWidget {
  const SessionSheet({super.key, this.existing, this.courseId});
  final ClassSession? existing;
  final int? courseId;

  @override
  ConsumerState<SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends ConsumerState<SessionSheet> {
  final _form = GlobalKey<FormState>();
  late final ClassSession? s = widget.existing;
  late int? _courseId = s?.courseId ?? widget.courseId;

  /// Al crear se pueden marcar varios días a la vez (lunes y miércoles…).
  late final Set<int> _days = {
    s?.weekday ?? DateTime.now().weekday.clamp(1, 6),
  };
  late TimeOfDay _start = _toTime(s?.startMinute ?? 8 * 60);
  late TimeOfDay _end = _toTime(s?.endMinute ?? 10 * 60);
  late SessionKind _kind = s?.kind ?? SessionKind.presencial;
  late final _room = TextEditingController(text: s?.room ?? '');

  static TimeOfDay _toTime(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60);
  static int _toMinute(TimeOfDay t) => t.hour * 60 + t.minute;

  @override
  void dispose() {
    _room.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_days.isEmpty) {
      _snack('Elige al menos un día.');
      return;
    }
    if (_toMinute(_end) <= _toMinute(_start)) {
      _snack('La hora de fin debe ser después del inicio.');
      return;
    }
    final db = ref.read(databaseProvider);
    for (final day in _days) {
      await db.saveSession(
        ClassSessionsCompanion(
          id: s == null ? const Value.absent() : Value(s!.id),
          courseId: Value(_courseId!),
          weekday: Value(day),
          startMinute: Value(_toMinute(_start)),
          endMinute: Value(_toMinute(_end)),
          kind: Value(_kind),
          room: Value(_room.text.trim()),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              s == null ? 'Nueva clase en el horario' : 'Editar clase',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (widget.courseId == null || s != null) ...[
              CoursePicker(
                value: _courseId,
                allowNone: false,
                onChanged: (v) => setState(() => _courseId = v),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              s == null ? 'Días (puedes marcar varios)' : 'Día',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (var d = 1; d <= 7; d++)
                  FilterChip(
                    label: Text(weekdayShort[d - 1]),
                    tooltip: weekdayNames[d - 1],
                    showCheckmark: false,
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() {
                      if (s != null) _days.clear();
                      on || s != null ? _days.add(d) : _days.remove(d);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Empieza'),
                    subtitle: Text(fmtTime(atMinute(now, _toMinute(_start)))),
                    onTap: () async {
                      final t = await pickTime(context, _start);
                      if (t == null) return;
                      setState(() {
                        // Mantiene la duración al mover el inicio.
                        final len = _toMinute(_end) - _toMinute(_start);
                        _start = t;
                        final end = (_toMinute(t) + len).clamp(0, 24 * 60 - 1);
                        _end = _toTime(end);
                      });
                    },
                  ),
                ),
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Termina'),
                    subtitle: Text(fmtTime(atMinute(now, _toMinute(_end)))),
                    onTap: () async {
                      final t = await pickTime(context, _end);
                      if (t != null) setState(() => _end = t);
                    },
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in SessionKind.values)
                  ChoiceChip(
                    label: Text(k.label),
                    selected: k == _kind,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _room,
              decoration: const InputDecoration(
                labelText: 'Aula o enlace (opcional)',
                hintText: 'Si lo dejas vacío, se usa el aula del curso',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (s != null)
                  TextButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Quitar'),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        title: '¿Quitar esta clase del horario?',
                        message:
                            'La del ${weekdayNames[s!.weekday - 1].toLowerCase()} a las '
                            '${fmtTime(atMinute(now, s!.startMinute))} ya no aparecerá '
                            'en tu agenda ni te avisaremos de ella.',
                        action: 'Quitar',
                      );
                      if (!ok) return;
                      await ref.read(databaseProvider).deleteSession(s!.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
