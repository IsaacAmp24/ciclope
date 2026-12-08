import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/academic_snapshot.dart';
import '../domain/course_style.dart';
import '../domain/grade_calculator.dart';
import '../providers.dart';
import 'common.dart';
import 'courses/course_detail_screen.dart';
import 'profile_screen.dart';

/// Rendimiento: promedios del ciclo y de la carrera, y la historia por ciclo.
class GradesScreen extends ConsumerWidget {
  const GradesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(snapshotProvider).value;
    if (s == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final current = s.currentCycle;
    final rules = s.rules;
    final history = s.cycles.where((c) => c.average != null).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Notas')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          MetricRow(
            children: [
              MetricTile(
                label: 'Promedio acumulado',
                value: fmtGrade(s.careerAverage),
                footnote: 'ponderado por créditos',
              ),
              MetricTile(
                label: 'Promedio del ciclo',
                value: fmtGrade(current?.average),
                valueColor: gradeColor(context, current?.average, rules),
                footnote: 'con las notas de hoy',
              ),
            ],
          ),
          if (current != null && current.courses.isNotEmpty) ...[
            SectionHeader('Rendimiento · ${current.cycle.name}'),
            Card.outlined(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                child: Column(
                  children: [
                    for (final c
                        in [...current.courses]..sort(
                          (a, b) => (a.displayGrade ?? 99).compareTo(
                            b.displayGrade ?? 99,
                          ),
                        ))
                      _GradeBar(course: c, rules: rules),
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 6),
                      child: Text(
                        'La línea marca el ${fmtGrade(rules.passingThreshold)}, lo mínimo para aprobar'
                        '${rules.roundFinal ? ' con redondeo' : ''}. '
                        'Los cursos con menor nota van primero.',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (history.isNotEmpty) ...[
            const SectionHeader('Promedio por ciclo'),
            Card.outlined(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: _CycleHistory(cycles: history, rules: rules),
              ),
            ),
          ],
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.rule),
            title: Text(
              'Apruebas con ${fmtGrade(rules.passingGrade)}'
              '${rules.roundFinal ? ' · el promedio final se redondea' : ''}',
            ),
            subtitle: const Text('Cámbialo en Perfil y carrera.'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _GradeBar extends StatelessWidget {
  const _GradeBar({required this.course, required this.rules});
  final CourseView course;
  final GradeRules rules;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grade = course.displayGrade;
    final color = courseColor(course.course.colorIndex);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CourseDetailScreen(courseId: course.course.id),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    course.course.name,
                    style: theme.textTheme.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  fmtGrade(grade),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: gradeColor(context, grade, rules),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final threshold = rules.passingThreshold / maxGrade * w;
                return SizedBox(
                  height: 10,
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      Container(
                        width: ((grade ?? 0) / maxGrade * w).clamp(0, w),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      Positioned(
                        left: threshold - 1,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          width: 2,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Columnas simples con el promedio de cada ciclo.
class _CycleHistory extends StatelessWidget {
  const _CycleHistory({required this.cycles, required this.rules});
  final List<CycleView> cycles;
  final GradeRules rules;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const height = 120.0;
    return SizedBox(
      height: height + 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final c in cycles)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      fmtGrade(c.average),
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: (c.average! / maxGrade * height).clamp(4, height),
                      decoration: BoxDecoration(
                        color: c.cycle.isCurrent
                            ? theme.colorScheme.tertiary
                            : theme.colorScheme.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${c.cycle.number}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
