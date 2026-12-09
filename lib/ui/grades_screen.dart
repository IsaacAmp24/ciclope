import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/academic_snapshot.dart';
import '../domain/course_style.dart';
import '../domain/grade_calculator.dart';
import '../providers.dart';
import 'common.dart';
import 'courses/course_detail_screen.dart';
import 'profile_screen.dart';
import 'theme/app_theme.dart';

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
          _Summary(snapshot: s),
          if (current != null && current.courses.isNotEmpty) ...[
            SectionHeader('Rendimiento · ${current.cycle.name}'),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 2,
                            height: 12,
                            color: theme.colorScheme.onSurface,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Mínimo para aprobar · '
                            '${fmtGrade(rules.passingThreshold)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (history.isNotEmpty) ...[
            const SectionHeader('Promedio por ciclo'),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                child: _CycleHistory(cycles: history, rules: rules),
              ),
            ),
          ],
          const SizedBox(height: 20),
          GroupCard([
            ListTile(
              leading: const Icon(Icons.rule),
              title: Text('Apruebas con ${fmtGrade(rules.passingGrade)}'),
              subtitle: Text(
                rules.roundFinal
                    ? 'El promedio final se redondea'
                    : 'Sin redondeo',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              ),
            ),
          ]),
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
                    style: w(theme.textTheme.bodyMedium, 600),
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
                  height: 8,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      Container(
                        width: ((grade ?? 0) / maxGrade * w).clamp(0, w),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      Positioned(
                        left: threshold - 1,
                        top: -2,
                        bottom: -2,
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
    final primary = theme.colorScheme.primary;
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
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.cycle.isCurrent
                            ? null
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: (c.average! / maxGrade * height).clamp(4, height),
                      decoration: BoxDecoration(
                        color: c.cycle.isCurrent
                            ? primary
                            : primary.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${c.cycle.number}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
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

/// Cabecera en el color del tema: promedio acumulado y el del ciclo.
class _Summary extends StatelessWidget {
  const _Summary({required this.snapshot});
  final AcademicSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final p = Brand.of(context);
    final text = Theme.of(context).textTheme;
    final current = snapshot.currentCycle;
    Widget number(String value, String label, {bool big = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: w(big ? text.displaySmall : text.headlineSmall, 700).copyWith(
            color: p.onHero,
            letterSpacing: big ? -1.2 : -0.5,
            height: 1,
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: text.bodySmall?.copyWith(color: p.onHeroMuted)),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: p.hero,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: number(
              fmtGrade(snapshot.careerAverage),
              'Promedio acumulado',
              big: true,
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: p.heroTile,
              borderRadius: BorderRadius.circular(16),
            ),
            child: number(
              fmtGrade(current?.average),
              current == null ? 'Ciclo actual' : current.cycle.name,
            ),
          ),
        ],
      ),
    );
  }
}
