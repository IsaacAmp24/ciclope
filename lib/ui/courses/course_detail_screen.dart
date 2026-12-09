import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/academic_snapshot.dart';
import '../../domain/course_style.dart';
import '../../domain/grade_calculator.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
import '../agenda/course_agenda_section.dart';
import '../study/course_study_section.dart';
import 'course_curriculum_section.dart';
import 'course_form_screen.dart';

class CourseDetailScreen extends ConsumerWidget {
  const CourseDetailScreen({super.key, required this.courseId});
  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(snapshotProvider).value;
    final view = s?.courseById(courseId);
    if (view == null) {
      return Scaffold(appBar: AppBar());
    }
    final c = view.course;
    final color = courseColor(c.colorIndex);
    final db = ref.read(databaseProvider);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Editar curso',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    CourseFormScreen(cycleId: c.cycleId, existing: c),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Eliminar curso',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await confirm(
                context,
                title: '¿Eliminar ${c.name}?',
                message: 'Se eliminarán también sus evaluaciones y notas.',
              );
              if (!ok) return;
              await db.deleteCourse(c.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Evaluación'),
        onPressed: () => showComponentSheet(
          context,
          ref,
          courseId: c.id,
          order: view.components.length,
          remainingWeight: (100 - view.grades.totalWeight)
              .clamp(0, 100)
              .toDouble(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _Header(course: c, color: color),
          const SizedBox(height: 20),
          if (view.hasFormula) ...[
            _SummaryCard(view: view, color: color),
            if (view.grades.hasPending) ...[
              const SizedBox(height: 12),
              _Simulator(view: view),
            ],
            if (!view.grades.weightsAreComplete)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Card(
                  margin: EdgeInsets.zero,
                  color: Theme.of(context).colorScheme.tertiaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(
                      'Los pesos suman ${view.grades.totalWeight.toStringAsFixed(0)}%',
                    ),
                    subtitle: const Text(
                      'Deberían sumar 100%. Mientras tanto, los cálculos se ajustan a lo que hay.',
                    ),
                  ),
                ),
              ),
            const SectionHeader('Evaluaciones'),
            for (final comp in view.components)
              _ComponentCard(view: comp, color: color, courseId: c.id),
          ] else
            EmptyState(
              icon: Icons.calculate_outlined,
              title: 'Agrega cómo se evalúa este curso',
              message: c.manualFinalGrade != null
                  ? 'Este curso tiene nota final ${fmtGrade(c.manualFinalGrade)} escrita a mano. '
                        'Si quieres el detalle, agrega sus evaluaciones con su peso.'
                  : 'Por ejemplo: prácticas 30%, parcial 30%, final 40%. '
                        'Copia la fórmula del sílabo y la app calcula todo lo demás.',
            ),
          CourseCurriculumSection(course: c),
          CourseAgendaSection(course: c),
          CourseStudySection(course: c),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.course, required this.color});
  final Course course;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final meta = [
      if (course.room.isNotEmpty) course.room,
      '${course.credits} créditos',
      course.status.label,
      if (course.code.isNotEmpty) course.code,
    ].join(' · ');
    final people = [
      if (course.teacher.isNotEmpty) course.teacher,
      if (course.teacherEmail.isNotEmpty) course.teacherEmail,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(courseIcon(course.iconKey), color: color, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(course.name, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              for (final line in people)
                Text(
                  line,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              Text(
                meta,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.view, required this.color});
  final CourseView view;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;
    final g = view.grades;
    final rules = view.rules;
    final finalGrade = view.finalGrade;
    final good = goodColor(context);
    final bad = theme.colorScheme.error;

    Widget big(String value, Color? valueColor, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: w(
            text.displaySmall,
            700,
          ).copyWith(color: valueColor, letterSpacing: -1.2, height: 1),
        ),
        const SizedBox(height: 6),
        Text(label, style: text.bodySmall?.copyWith(color: muted)),
      ],
    );
    Widget stat(String label, String value, Color? valueColor) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: text.bodySmall?.copyWith(color: muted)),
          const SizedBox(width: 10),
          Text(value, style: text.titleSmall?.copyWith(color: valueColor)),
        ],
      ),
    );

    final Widget body;
    if (finalGrade != null) {
      final passed = rules.passes(finalGrade);
      final tone = passed ? good : bad;
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: big(
              fmtGrade(finalGrade),
              gradeColor(context, finalGrade, rules),
              rules.roundFinal
                  ? 'Promedio final · redondeado '
                        '${rules.displayFinal(finalGrade).toStringAsFixed(0)}'
                  : 'Promedio final',
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              passed ? 'Aprobado' : 'Desaprobado',
              style: text.labelLarge?.copyWith(color: tone),
            ),
          ),
        ],
      );
    } else {
      final need = view.toPass;
      final (needValue, needColor) = switch (need) {
        AlreadyReached() => ('Asegurado', good),
        NotReachable() => ('No llega', bad),
        NeedScore(:final score) => (
          score.toStringAsFixed(1),
          score > 15 ? bad : null,
        ),
      };
      final evaluated = g.evaluatedWeight;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: big(
                  fmtGrade(g.currentAverage),
                  gradeColor(context, g.currentAverage, rules),
                  'Promedio actual',
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  stat('Para aprobar', needValue, needColor),
                  stat('Máximo posible', fmtGrade(g.maxPossible), null),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: evaluated / 100,
                    minHeight: 6,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${evaluated.round()}% evaluado',
                style: text.labelSmall?.copyWith(color: muted),
              ),
            ],
          ),
        ],
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(18), child: body),
    );
  }
}

/// "Si saco X en todo lo que falta, ¿con cuánto termino?"
class _Simulator extends StatefulWidget {
  const _Simulator({required this.view});
  final CourseView view;

  @override
  State<_Simulator> createState() => _SimulatorState();
}

class _SimulatorState extends State<_Simulator> {
  double _score = 14;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rules = widget.view.rules;
    final result = widget.view.grades.finalAssuming(_score);
    final passed = rules.passes(result);
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Simulador', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: theme.textTheme.bodyMedium,
                children: [
                  const TextSpan(text: 'Si sacas '),
                  TextSpan(
                    text: _score.toStringAsFixed(1),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const TextSpan(text: ' en todo lo que falta, terminas con '),
                  TextSpan(
                    text: result.toStringAsFixed(1),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: gradeColor(context, result, rules),
                    ),
                  ),
                  TextSpan(text: passed ? ' y apruebas.' : ' y no apruebas.'),
                ],
              ),
            ),
            Slider(
              value: _score,
              min: 0,
              max: maxGrade,
              divisions: 40,
              label: _score.toStringAsFixed(1),
              onChanged: (v) => setState(() => _score = v),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComponentCard extends ConsumerWidget {
  const _ComponentCard({
    required this.view,
    required this.color,
    required this.courseId,
  });

  final ComponentView view;
  final Color color;
  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final comp = view.component;
    final input = view.input;
    final db = ref.read(databaseProvider);
    final rule = [
      '${comp.count} ${comp.count == 1 ? 'nota' : 'notas'}',
      if (comp.dropLowest > 0)
        comp.dropLowest == 1
            ? 'se elimina la más baja'
            : 'se eliminan las ${comp.dropLowest} más bajas',
    ].join(' · ');

    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Text(
                        '${comp.name} · ${comp.weight.toStringAsFixed(comp.weight % 1 == 0 ? 0 : 1)}%',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(rule, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Text(
                  fmtGrade(input.currentAverage),
                  style: theme.textTheme.titleMedium,
                ),
                PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await showComponentSheet(
                        context,
                        ref,
                        courseId: courseId,
                        existing: comp,
                      );
                    } else {
                      final ok = await confirm(
                        context,
                        title: '¿Eliminar ${comp.name}?',
                        message: 'Se eliminarán sus notas.',
                      );
                      if (ok) await db.deleteComponent(comp.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var slot = 0; slot < comp.count; slot++)
                  _GradeSlot(
                    label: comp.count == 1 ? comp.name : '${slot + 1}',
                    score: view.scores[slot],
                    color: color,
                    onTap: () async {
                      final result = await showGradeDialog(
                        context,
                        title: comp.count == 1
                            ? comp.name
                            : '${comp.name} ${slot + 1}',
                        initial: view.scores[slot],
                      );
                      switch (result) {
                        case GradeSet(:final score):
                          await db.setGrade(comp.id, slot, score);
                        case GradeCleared():
                          await db.setGrade(comp.id, slot, null);
                        case null:
                          break;
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GradeSlot extends StatelessWidget {
  const _GradeSlot({
    required this.label,
    required this.score,
    required this.color,
    required this.onTap,
  });

  final String label;
  final double? score;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filled = score != null;
    return Semantics(
      button: true,
      label: filled ? '$label: ${fmtGrade(score)}' : '$label: sin nota',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 56),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: filled
                ? color.withValues(alpha: 0.14)
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                filled ? fmtGrade(score) : '—',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: filled ? null : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.labelSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para crear o editar un componente de la fórmula de notas.
Future<void> showComponentSheet(
  BuildContext context,
  WidgetRef ref, {
  required int courseId,
  GradeComponent? existing,
  int order = 0,
  double remainingWeight = 0,
}) {
  final name = TextEditingController(text: existing?.name ?? '');
  final weight = TextEditingController(
    text: existing != null
        ? existing.weight.toStringAsFixed(existing.weight % 1 == 0 ? 0 : 1)
        : (remainingWeight > 0 ? remainingWeight.toStringAsFixed(0) : ''),
  );
  final count = TextEditingController(text: '${existing?.count ?? 1}');
  final drop = TextEditingController(text: '${existing?.dropLowest ?? 0}');
  final form = GlobalKey<FormState>();
  final digits = [FilteringTextInputFormatter.digitsOnly];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              existing == null ? 'Nueva evaluación' : 'Editar evaluación',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: name,
              autofocus: existing == null,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                hintText: 'Prácticas calificadas',
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Completa el nombre' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: weight,
                    decoration: const InputDecoration(
                      labelText: 'Peso',
                      suffixText: '%',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) {
                      final w = double.tryParse((v ?? '').replaceAll(',', '.'));
                      return (w == null || w <= 0 || w > 100)
                          ? '1 a 100'
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: count,
                    decoration: const InputDecoration(
                      labelText: 'Cantidad de notas',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (n == null || n < 1 || n > 20) ? '1 a 20' : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: drop,
              decoration: const InputDecoration(
                labelText: 'Notas más bajas que se eliminan',
                helperText:
                    'Por ejemplo 1 si "se elimina la práctica más baja".',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              validator: (v) {
                final d = int.tryParse(v ?? '');
                final n = int.tryParse(count.text) ?? 1;
                if (d == null || d < 0) return 'Escribe 0 o más';
                if (d >= n) return 'Debe quedar al menos una nota';
                return null;
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  await ref
                      .read(databaseProvider)
                      .saveComponent(
                        GradeComponentsCompanion(
                          id: existing == null
                              ? const Value.absent()
                              : Value(existing.id),
                          courseId: Value(courseId),
                          name: Value(name.text.trim()),
                          weight: Value(
                            double.parse(weight.text.replaceAll(',', '.')),
                          ),
                          count: Value(int.parse(count.text)),
                          dropLowest: Value(int.parse(drop.text)),
                          sortOrder: existing == null
                              ? Value(order)
                              : const Value.absent(),
                        ),
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
