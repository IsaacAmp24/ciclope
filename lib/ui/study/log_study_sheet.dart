import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/reminders.dart';
import '../../domain/study.dart';
import '../../providers.dart';
import '../agenda/course_picker.dart';
import '../common.dart';

/// Registrar (o corregir) un rato de estudio hecho sin el pomodoro.
Future<void> showLogStudySheet(
  BuildContext context, {
  StudySession? existing,
  int? courseId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _LogStudySheet(existing: existing, courseId: courseId),
);

class _LogStudySheet extends ConsumerStatefulWidget {
  const _LogStudySheet({this.existing, this.courseId});
  final StudySession? existing;
  final int? courseId;

  @override
  ConsumerState<_LogStudySheet> createState() => _LogStudySheetState();
}

class _LogStudySheetState extends ConsumerState<_LogStudySheet> {
  late final StudySession? s = widget.existing;
  late int? _courseId = s?.courseId ?? widget.courseId;
  late int? _topicId = s?.topicId;
  late int _minutes = s?.minutes ?? 60;
  late DateTime _start =
      s?.start ?? DateTime.now().subtract(Duration(minutes: _minutes));
  late final _note = TextEditingController(text: s?.note ?? '');
  late final _custom = TextEditingController();

  static const _presets = [15, 30, 45, 60, 90, 120];

  @override
  void dispose() {
    _note.dispose();
    _custom.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final custom = int.tryParse(_custom.text.trim());
    final minutes = custom ?? _minutes;
    if (minutes <= 0 || minutes > 16 * 60) {
      snack(context, 'Escribe entre 1 y 960 minutos.');
      return;
    }
    await ref
        .read(databaseProvider)
        .saveStudySession(
          StudySessionsCompanion(
            id: s == null ? const Value.absent() : Value(s!.id),
            courseId: Value(_courseId),
            topicId: Value(_topicId),
            start: Value(_start),
            minutes: Value(minutes),
            isPomodoro: Value(s?.isPomodoro ?? false),
            note: Value(_note.text.trim()),
          ),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final study = ref.watch(studyProvider).value;
    final topics = _courseId == null || study == null
        ? const <Topic>[]
        : study.topicsOf(_courseId!);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(
            s == null ? 'Registrar estudio' : 'Editar rato de estudio',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          CoursePicker(
            value: _courseId,
            onChanged: (v) => setState(() {
              _courseId = v;
              _topicId = null;
            }),
          ),
          if (topics.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: topics.any((t) => t.id == _topicId)
                  ? _topicId
                  : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tema (opcional)'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Todo el curso'),
                ),
                for (final t in topics)
                  DropdownMenuItem<int?>(
                    value: t.id,
                    child: Text(t.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _topicId = v),
            ),
          ],
          const SizedBox(height: 16),
          Text('¿Cuánto?', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in _presets)
                ChoiceChip(
                  label: Text(fmtMinutes(m)),
                  selected: _custom.text.isEmpty && _minutes == m,
                  onSelected: (_) => setState(() {
                    _minutes = m;
                    _custom.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _custom,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Otro (minutos)',
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          Row(
            children: [
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Día'),
                  subtitle: Text(fmtDate(_start)),
                  onTap: () async {
                    final d = await pickDate(context, _start);
                    if (d == null) return;
                    setState(
                      () => _start = DateTime(
                        d.year,
                        d.month,
                        d.day,
                        _start.hour,
                        _start.minute,
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Empezaste'),
                  subtitle: Text(fmtTime(_start)),
                  onTap: () async {
                    final t = await pickTime(
                      context,
                      TimeOfDay.fromDateTime(_start),
                    );
                    if (t == null) return;
                    setState(
                      () => _start = DateTime(
                        _start.year,
                        _start.month,
                        _start.day,
                        t.hour,
                        t.minute,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'Nota (opcional)',
              hintText: 'Qué repasaste, qué te faltó…',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (s != null)
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Borrar'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      title: '¿Borrar este rato de estudio?',
                      message:
                          'Se descontarán ${fmtMinutes(s!.minutes)} de tus horas.',
                      action: 'Borrar',
                    );
                    if (!ok) return;
                    await ref.read(databaseProvider).deleteStudySession(s!.id);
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
    );
  }
}
