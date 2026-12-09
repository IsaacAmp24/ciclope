import 'package:flutter/services.dart';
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
import 'theme/app_theme.dart';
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

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _Hero(snapshot: s, dateLine: dateLine),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const NowNextCard(),
              if (attention.isNotEmpty) ...[
                const SectionHeader('Necesitan atención'),
                for (final c in attention) _RiskCard(course: c),
              ],
              const TodayAgendaSections(),
              const TodayStudyCard(),
              if (career.motto.isNotEmpty) ...[
                const SizedBox(height: 28),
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
        ),
      ],
    );
  }
}

/// Cabecera de color: saludo, promedios y avance de la carrera.
class _Hero extends StatelessWidget {
  const _Hero({required this.snapshot, required this.dateLine});
  final AcademicSnapshot snapshot;
  final String dateLine;

  @override
  Widget build(BuildContext context) {
    final p = Brand.of(context);
    final text = Theme.of(context).textTheme;
    final s = snapshot;
    final career = s.career!;
    final cycle = s.currentCycle;
    final graduation = career.expectedGraduation;
    final top = MediaQuery.paddingOf(context).top;
    final light =
        ThemeData.estimateBrightnessForColor(p.hero) == Brightness.dark;

    Widget tile(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: p.heroTile,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: w(
                text.headlineLarge,
                700,
              ).copyWith(color: p.onHero, letterSpacing: -1, height: 1.05),
            ),
            const SizedBox(height: 2),
            Text(label, style: text.bodySmall?.copyWith(color: p.onHeroMuted)),
          ],
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Container(
        padding: EdgeInsets.fromLTRB(20, top + 16, 20, 20),
        decoration: BoxDecoration(
          color: p.hero,
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(28),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateLine,
                        style: text.bodySmall?.copyWith(color: p.onHeroMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Hola, ${career.studentName}',
                        style: text.headlineMedium?.copyWith(color: p.onHero),
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Perfil y carrera',
                  style: IconButton.styleFrom(
                    backgroundColor: p.heroTile,
                    foregroundColor: p.onHero,
                  ),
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
            Row(
              spacing: 10,
              children: [
                tile(
                  fmtGrade(cycle?.average),
                  cycle == null ? 'Sin ciclo actual' : 'Promedio del ciclo',
                ),
                tile(fmtGrade(s.careerAverage), 'Promedio de la carrera'),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: s.progress,
                minHeight: 6,
                color: p.accent,
                backgroundColor: p.heroTile,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              [
                '${s.approvedCredits} de ${s.totalCredits} créditos aprobados',
                if (graduation != null)
                  'egreso ${DateFormat('MMM yyyy', 'es').format(graduation)}',
              ].join(' · '),
              style: text.bodySmall?.copyWith(color: p.onHeroMuted),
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
