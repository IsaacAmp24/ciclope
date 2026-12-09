import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../domain/study.dart';
import '../../providers.dart';
import '../common.dart';
import 'cards_screen.dart';
import 'log_study_sheet.dart';
import 'pomodoro_screen.dart';
import 'review_screen.dart';
import 'topic_screen.dart';

/// En el detalle del curso: horas, temas y tarjetas.
class CourseStudySection extends ConsumerWidget {
  const CourseStudySection({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final study = ref.watch(studyProvider).value;
    if (study == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final topics = study.topicsOf(course.id);
    final mastered = topics
        .where((t) => t.status == TopicStatus.dominado)
        .length;
    final cards = study.cardsOf(courseId: course.id);
    final due = study.dueCards(now, courseId: course.id);
    final week = study.minutesThisWeek(now, courseId: course.id);
    final total = study.totalMinutes(courseId: course.id);
    final active = course.status == CourseStatus.enCurso;
    final color = courseColor(course.colorIndex);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Estudio',
          trailing: active
              ? TextButton.icon(
                  icon: const Icon(Icons.timer_outlined, size: 18),
                  label: const Text('Pomodoro'),
                  onPressed: () => openPomodoro(context, courseId: course.id),
                )
              : null,
        ),
        MetricRow(
          children: [
            MetricTile(
              label: 'Esta semana',
              value: fmtMinutes(week),
              footnote: total > week ? 'Total: ${fmtMinutes(total)}' : null,
            ),
            MetricTile(
              label: 'Temas dominados',
              value: topics.isEmpty ? '—' : '$mastered de ${topics.length}',
            ),
            MetricTile(
              label: 'Tarjetas',
              value: '${cards.length}',
              footnote: due.isEmpty ? null : '${reviewSize(due)} para hoy',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Registrar'),
              onPressed: () => showLogStudySheet(context, courseId: course.id),
            ),
            TextButton.icon(
              icon: const Icon(Icons.style_outlined, size: 18),
              label: Text(due.isEmpty ? 'Tarjetas' : 'Repasar'),
              onPressed: () => due.isEmpty
                  ? Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CardsScreen(courseId: course.id),
                      ),
                    )
                  : openReview(context, courseId: course.id),
            ),
          ],
        ),
        SectionHeader(
          'Temas',
          trailing: TextButton.icon(
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Tema'),
            onPressed: () => openTopic(context, courseId: course.id),
          ),
        ),
        if (topics.isEmpty)
          Text(
            'Anota los temas del sílabo y marca cuáles ya dominas: así sabes qué '
            'te falta antes de cada examen. Cada tema puede tener apuntes, '
            'enlaces y tarjetas.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          GroupCard([
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: mastered / topics.length,
                        minHeight: 6,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                  Text(
                    '$mastered de ${topics.length} dominados',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            for (final t in topics)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 4, right: 12),
                leading: IconButton(
                  tooltip: 'Cambiar a "${nextTopicStatus(t.status).label}"',
                  icon: Icon(
                    topicIcon(t.status),
                    color: t.status == TopicStatus.dominado ? color : null,
                  ),
                  onPressed: () => ref
                      .read(databaseProvider)
                      .saveTopic(
                        TopicsCompanion(
                          id: Value(t.id),
                          status: Value(nextTopicStatus(t.status)),
                        ),
                      ),
                ),
                title: Text(
                  t.title,
                  style: t.status == TopicStatus.dominado
                      ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
                      : null,
                ),
                subtitle: Text(
                  [
                    t.status.label,
                    if (study.cardsOf(topicId: t.id).length case final n
                        when n > 0)
                      n == 1 ? '1 tarjeta' : '$n tarjetas',
                    if (t.notes.isNotEmpty) 'con apuntes',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    openTopic(context, existing: t, courseId: course.id),
              ),
          ]),
      ],
    );
  }
}
