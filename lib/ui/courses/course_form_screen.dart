import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../providers.dart';
import '../common.dart';

class CourseFormScreen extends ConsumerStatefulWidget {
  const CourseFormScreen({
    super.key,
    required this.cycleId,
    this.existing,
    this.suggestedColor = 0,
    this.defaultStatus = CourseStatus.enCurso,
  });

  final int cycleId;
  final Course? existing;
  final int suggestedColor;
  final CourseStatus defaultStatus;

  @override
  ConsumerState<CourseFormScreen> createState() => _CourseFormScreenState();
}

class _CourseFormScreenState extends ConsumerState<CourseFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Course? e = widget.existing;
  late final _name = TextEditingController(text: e?.name ?? '');
  late final _code = TextEditingController(text: e?.code ?? '');
  late final _credits = TextEditingController(text: '${e?.credits ?? 4}');
  late final _teacher = TextEditingController(text: e?.teacher ?? '');
  late final _email = TextEditingController(text: e?.teacherEmail ?? '');
  late final _room = TextEditingController(text: e?.room ?? '');
  late final _finalGrade = TextEditingController(
    text: e?.manualFinalGrade?.toString() ?? '',
  );
  late int _color =
      e?.colorIndex ?? widget.suggestedColor % courseColors.length;
  late String _icon = e?.iconKey ?? 'book';
  late CourseStatus _status = e?.status ?? widget.defaultStatus;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final manual = _finalGrade.text.trim().isEmpty
        ? null
        : parseGrade(_finalGrade.text);
    await ref
        .read(databaseProvider)
        .saveCourse(
          CoursesCompanion(
            id: e == null ? const Value.absent() : Value(e!.id),
            cycleId: Value(widget.cycleId),
            name: Value(_name.text.trim()),
            code: Value(_code.text.trim()),
            credits: Value(int.parse(_credits.text)),
            teacher: Value(_teacher.text.trim()),
            teacherEmail: Value(_email.text.trim()),
            room: Value(_room.text.trim()),
            colorIndex: Value(_color),
            iconKey: Value(_icon),
            status: Value(_status),
            manualFinalGrade: Value(manual),
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = courseColor(_color);
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? 'Nuevo curso' : 'Editar curso'),
        actions: [TextButton(onPressed: _save, child: const Text('Guardar'))],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre del curso'),
              textCapitalization: TextCapitalization.sentences,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Completa el nombre' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _code,
                    decoration: const InputDecoration(
                      labelText: 'Código (opcional)',
                    ),
                    textCapitalization: TextCapitalization.characters,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 110,
                  child: TextFormField(
                    controller: _credits,
                    decoration: const InputDecoration(labelText: 'Créditos'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (n == null || n < 0 || n > 30) ? '0 a 30' : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<CourseStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: [
                for (final s in CourseStatus.values)
                  DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
            const SectionHeader('Color e ícono'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < courseColors.length; i++)
                  Semantics(
                    label: 'Color ${i + 1}',
                    selected: i == _color,
                    button: true,
                    child: GestureDetector(
                      onTap: () => setState(() => _color = i),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: courseColors[i],
                        child: i == _color
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in courseIcons.entries)
                  IconButton(
                    tooltip: entry.key,
                    isSelected: entry.key == _icon,
                    style: IconButton.styleFrom(
                      backgroundColor: entry.key == _icon
                          ? color.withValues(alpha: 0.18)
                          : theme.colorScheme.surfaceContainerHighest,
                      foregroundColor: entry.key == _icon ? color : null,
                    ),
                    icon: Icon(entry.value),
                    onPressed: () => setState(() => _icon = entry.key),
                  ),
              ],
            ),
            const SectionHeader('Docente y aula'),
            TextFormField(
              controller: _teacher,
              decoration: const InputDecoration(labelText: 'Docente'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              decoration: const InputDecoration(
                labelText: 'Correo del docente',
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _room,
              decoration: const InputDecoration(
                labelText: 'Aula',
                hintText: 'B-204 o Virtual',
              ),
            ),
            const SectionHeader('Nota final escrita a mano'),
            TextFormField(
              controller: _finalGrade,
              decoration: const InputDecoration(
                labelText: 'Nota final (opcional)',
                helperText: 'Para cursos de ciclos pasados sin el detalle de evaluaciones.',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [gradeInputFormatter],
              validator: (v) =>
                  (v == null || v.trim().isEmpty || parseGrade(v) != null)
                  ? null
                  : 'De 0 a 20',
            ),
          ],
        ),
      ),
    );
  }
}
