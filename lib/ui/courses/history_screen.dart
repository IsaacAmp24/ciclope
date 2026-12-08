import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database.dart';
import '../../domain/history.dart';
import '../../providers.dart';
import '../common.dart';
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
                MetricRow(
                  children: [
                    MetricTile(
                      label: 'Promedio acumulado',
                      value: fmtGrade(s.careerAverage),
                      footnote: change == null
                          ? null
                          : change.abs() < 0.05
                          ? 'Igual que el ciclo anterior'
                          : '${change > 0 ? '+' : '−'}${change.abs().toStringAsFixed(1)} el último ciclo',
                    ),
                    MetricTile(
                      label: 'Créditos aprobados',
                      value: '${s.approvedCredits}',
                      footnote: s.totalCredits == 0
                          ? null
                          : 'de ${s.totalCredits}',
                    ),
                    MetricTile(
                      label: 'Cursos aprobados',
                      value: '${h.approvedCourses}',
                      footnote: h.failedCourses == 0
                          ? 'Sin desaprobados'
                          : h.failedCourses == 1
                          ? '1 desaprobado'
                          : '${h.failedCourses} desaprobados',
                    ),
                  ],
                ),
                if (best != null ||
                    retaken.isNotEmpty ||
                    h.withdrawnCourses > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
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
                  Card.outlined(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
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
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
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
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.isCurrent ? '${cy.name} · en curso' : cy.name,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        [
                          ?dates,
                          r.isCurrent
                              ? '${r.creditsTaken} cr matriculados'
                              : '${r.creditsApproved} de ${r.creditsTaken} cr aprobados',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      fmtGrade(r.average),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: gradeColor(context, r.average, rules),
                        fontWeight: FontWeight.w600,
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
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: gradeColor(context, c.displayGrade, rules),
                  ),
                ),
                onTap: () => openCourse(context, c.course.id),
              ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
