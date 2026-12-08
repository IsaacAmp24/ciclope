import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/academic_snapshot.dart';
import '../domain/course_style.dart';
import '../domain/grade_calculator.dart';
import '../providers.dart';
import 'common.dart';
import 'courses/course_detail_screen.dart';
import 'profile_screen.dart';
import 'study/today_study_card.dart';
import 'today_agenda.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(snapshotProvider).value;
    if (s == null || s.career == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final career = s.career!;
    final now = DateTime.now();
    final cycle = s.currentCycle;
    final week = cycle?.weekOf(now);
    final dateLine = [
      toBeginningOfSentenceCase(
        DateFormat("EEEE d 'de' MMMM", 'es').format(now),
      ),
      if (week != null) 'Semana ${week.$1} de ${week.$2}',
    ].join(' · ');
    final attention = s.coursesNeedingAttention;
    final inProgress = cycle?.courses.length ?? 0;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dateLine, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      'Hola, ${career.studentName}',
                      style: theme.textTheme.headlineSmall,
                    ),
                    Text(
                      [career.careerName, ?cycle?.cycle.name].join(' · '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Perfil y carrera',
                icon: const Icon(Icons.person_outline),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const NowNextCard(),
          if (attention.isNotEmpty) ...[
            const SectionHeader('Necesitan atención'),
            for (final c in attention) _RiskCard(course: c),
          ],
          const TodayAgendaSections(),
          const TodayStudyCard(),
          const SectionHeader('Tu carrera'),
          _ProgressCard(snapshot: s),
          const SizedBox(height: 12),
          MetricRow(
            children: [
              MetricTile(
                icon: Icons.trending_up,
                label: 'Promedio del ciclo',
                value: fmtGrade(cycle?.average),
                footnote: inProgress == 0
                    ? 'sin cursos este ciclo'
                    : 'con las notas de hoy',
                valueColor: gradeColor(context, cycle?.average, s.rules),
              ),
              MetricTile(
                icon: Icons.workspace_premium_outlined,
                label: 'Promedio acumulado',
                value: fmtGrade(s.careerAverage),
                footnote: 'ponderado por créditos',
              ),
            ],
          ),
          if (career.motto.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              '“${career.motto}”',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.snapshot});
  final AcademicSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = snapshot;
    final on = theme.colorScheme.onPrimaryContainer;
    final graduation = s.career?.expectedGraduation;
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mi camino a la graduación',
              style: theme.textTheme.titleSmall?.copyWith(color: on),
            ),
            const SizedBox(height: 6),
            Text(
              '${(s.progress * 100).round()}%',
              style: theme.textTheme.displaySmall?.copyWith(
                color: on,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: s.progress,
                minHeight: 10,
                backgroundColor: on.withValues(alpha: 0.15),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${s.approvedCredits} de ${s.totalCredits} créditos aprobados'
              ' · ${s.closedCycles} de ${s.cycles.length} ciclos cerrados',
              style: theme.textTheme.bodySmall?.copyWith(color: on),
            ),
            if (graduation != null)
              Text(
                'Graduación estimada: ${DateFormat('MMMM yyyy', 'es').format(graduation)}',
                style: theme.textTheme.bodySmall?.copyWith(color: on),
              ),
          ],
        ),
      ),
    );
  }
}

class _RiskCard extends StatelessWidget {
  const _RiskCard({required this.course});
  final CourseView course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = course;
    final g = c.grades;
    final pending = (100 - g.evaluatedWeight).round();
    final need = c.toPass;
    final (bg, fg, label) = switch (c.risk) {
      Risk.lost => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        'Riesgo alto',
      ),
      Risk.high => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        'En riesgo',
      ),
      _ => (scheme.tertiaryContainer, scheme.onTertiaryContainer, 'Atento'),
    };
    final detail = switch (need) {
      NotReachable() =>
        'Ya no alcanza el ${fmtGrade(c.rules.passingGrade)} (máximo posible ${fmtGrade(g.maxPossible)}). '
            'Revisa si hay sustitutorio.',
      NeedScore(:final score) =>
        'Para aprobar necesitas ${score.toStringAsFixed(1)} de promedio en el $pending% que falta.',
      AlreadyReached() => 'Ya tienes la nota asegurada.',
    };
    return Card(
      color: bg,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CourseDetailScreen(courseId: c.course.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: courseColor(c.course.colorIndex),
                foregroundColor: Colors.white,
                child: Icon(courseIcon(c.course.iconKey), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$label · promedio ${fmtGrade(g.currentAverage)}',
                      style: theme.textTheme.labelMedium?.copyWith(color: fg),
                    ),
                    Text(
                      c.course.name,
                      style: theme.textTheme.titleMedium?.copyWith(color: fg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: theme.textTheme.bodySmall?.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}
