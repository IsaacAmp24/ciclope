import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database.dart';
import '../../domain/history.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
import 'curriculum_screen.dart' show openCourse;
import 'history_chart.dart';
import 'history_text.dart';
import 'subject_style.dart';

/// Historial académico: cómo fue cada ciclo y cómo se movió el promedio.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(historyProvider).value;
    final shareKey = GlobalKey();
    if (h == null) return const Scaffold();
    final s = h.snapshot;
    final theme = Theme.of(context);
    final change = h.lastCumulativeChange;
    final best = h.bestCycle;
    final retaken = h.retaken;

    Future<void> share() async {
      Rect? origin;
      final box = shareKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        origin = box.localToGlobal(Offset.zero) & box.size;
      }
      await SharePlus.instance.share(
        ShareParams(
          text: historyText(h),
          subject: 'Mi historial académico',
          sharePositionOrigin: origin,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial académico'),
        actions: [
          if (h.records.isNotEmpty)
            IconButton(
              key: shareKey,
              tooltip: 'Compartir como texto',
              icon: const Icon(Icons.ios_share_outlined),
              onPressed: share,
            ),
        ],
      ),
      body: h.records.isEmpty
          ? const EmptyState(
              icon: Icons.history_edu_outlined,
              title: 'Todavía no hay ciclos llevados',
              message:
                  'Cuando marques un ciclo como actual o cerrado, aquí verás su '
                  'promedio, el acumulado y cada curso.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _HistoryHero(
                  average: s.careerAverage,
                  change: change,
                  approvedCredits: s.approvedCredits,
                  totalCredits: s.totalCredits,
                  approvedCourses: h.approvedCourses,
                  failedCourses: h.failedCourses,
                ),
                if (best != null ||
                    retaken.isNotEmpty ||
                    h.withdrawnCourses > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        if (best != null)
                          _Fact(
                            icon: Icons.emoji_events_outlined,
                            text:
                                'Tu mejor ciclo: ${best.cycle.name}, con ${fmtGrade(best.average)}.',
                          ),
                        if (retaken.isNotEmpty)
                          _Fact(
                            icon: Icons.replay,
                            text:
                                'Volviste a llevar: ${retaken.map((x) => '${x.name} (${x.attempts.length} veces)').join(', ')}.',
                          ),
                        if (h.withdrawnCourses > 0)
                          _Fact(
                            icon: Icons.remove_circle_outline,
                            text: h.withdrawnCourses == 1
                                ? 'Te retiraste de 1 curso.'
                                : 'Te retiraste de ${h.withdrawnCourses} cursos.',
                          ),
                      ],
                    ),
                  ),
                if (h.records.length >= 2) ...[
                  const SectionHeader('Promedio por ciclo'),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
                      child: HistoryChart(
                        records: h.records,
                        passing: s.rules.passingGrade,
                      ),
                    ),
                  ),
                ],
                const SectionHeader('Ciclo por ciclo'),
                for (final r in h.records.reversed)
                  _CycleRecordCard(record: r, history: h),
                const SizedBox(height: 8),
                Text(
                  'El acumulado cuenta los cursos aprobados y desaprobados con '
                  'nota final, ponderados por créditos (también los intentos '
                  'desaprobados de un curso que después aprobaste).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

/// El acumulado en grande, en el color del tema, con créditos y cursos.
class _HistoryHero extends StatelessWidget {
  const _HistoryHero({
    required this.average,
    required this.change,
    required this.approvedCredits,
    required this.totalCredits,
    required this.approvedCourses,
    required this.failedCourses,
  });

  final double? average;
  final double? change;
  final int approvedCredits;
  final int totalCredits;
  final int approvedCourses;
  final int failedCourses;

  @override
  Widget build(BuildContext context) {
    final p = Brand.of(context);
    final text = Theme.of(context).textTheme;
    final delta = change;
    Widget tile(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: p.heroTile,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: w(
                text.titleLarge,
                700,
              ).copyWith(color: p.onHero, letterSpacing: -0.4),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: text.bodySmall?.copyWith(color: p.onHeroMuted),
              ),
            ),
          ],
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.hero,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmtGrade(average),
                style: w(
                  text.displaySmall,
                  700,
                ).copyWith(color: p.onHero, letterSpacing: -1.2, height: 1),
              ),
              const Spacer(),
              if (delta != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: p.heroTile,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    delta.abs() < 0.05
                        ? 'Igual que antes'
                        : '${delta > 0 ? '▲' : '▼'} ${delta.abs().toStringAsFixed(1)} el último ciclo',
                    style: w(text.labelMedium, 600).copyWith(color: p.onHero),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Promedio acumulado',
            style: text.bodySmall?.copyWith(color: p.onHeroMuted),
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                tile(
                  '$approvedCredits',
                  totalCredits == 0 ? 'Créditos' : 'Créditos de $totalCredits',
                ),
                tile('$approvedCourses', 'Aprobados'),
                tile('$failedCourses', 'Desaprobados'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _CycleRecordCard extends StatelessWidget {
  const _CycleRecordCard({required this.record, required this.history});
  final CycleRecord record;
  final AcademicHistory history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = record;
    final month = DateFormat('MMM yyyy', 'es');
    final cy = r.cycle;
    final rules = history.snapshot.rules;
    final dates = cy.startDate == null
        ? null
        : '${month.format(cy.startDate!)}'
              '${cy.endDate == null ? '' : ' – ${month.format(cy.endDate!)}'}';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.isCurrent ? '${cy.name} · en curso' : cy.name,
                        style: w(theme.textTheme.titleMedium, 700),
                      ),
                      Text(
                        [
                          ?dates,
                          r.isCurrent
                              ? '${r.creditsTaken} cr matriculados'
                              : '${r.creditsApproved} de ${r.creditsTaken} cr aprobados',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      fmtGrade(r.average),
                      style: w(theme.textTheme.headlineSmall, 700).copyWith(
                        color: gradeColor(context, r.average, rules),
                        letterSpacing: -0.5,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      r.isCurrent
                          ? 'parcial'
                          : 'acumulado ${fmtGrade(r.cumulative)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          for (final c in r.view.courses)
            if (history.curriculum.subjectOf(c.course.id) case final subject?)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: Icon(
                  AttemptLook.of(c, subject).icon,
                  size: 20,
                  color: AttemptLook.of(c, subject).accent(theme.colorScheme),
                ),
                title: Text(c.course.name),
                subtitle: Text(
                  [
                    c.course.status.label,
                    '${c.course.credits} cr',
                    if (subject.attempts.length > 1)
                      attemptLabel(subject.attemptNumber(c.course.id)),
                  ].join(' · '),
                ),
                trailing: Text(
                  fmtGrade(
                    c.course.status == CourseStatus.enCurso
                        ? c.displayGrade
                        : c.finalGrade,
                  ),
                  style: w(
                    theme.textTheme.bodyLarge,
                    700,
                  ).copyWith(color: gradeColor(context, c.displayGrade, rules)),
                ),
                onTap: () => openCourse(context, c.course.id),
              ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
