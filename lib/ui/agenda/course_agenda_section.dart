import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/agenda.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../common.dart';
import 'agenda_screen.dart';
import 'agenda_tile.dart';
import 'event_form_screen.dart';
import 'session_sheet.dart';
import 'task_tile.dart';

/// En el detalle del curso: su horario semanal y lo que se viene
/// (evaluaciones, entregas, tareas).
class CourseAgendaSection extends ConsumerWidget {
  const CourseAgendaSection({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agenda = ref.watch(agendaProvider).value;
    if (agenda == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final sessions = agenda.sessionsOf(course.id)
      ..sort(
        (a, b) => a.weekday != b.weekday
            ? a.weekday.compareTo(b.weekday)
            : a.startMinute.compareTo(b.startMinute),
      );
    final events = agenda.upcomingEvents(now, days: 60, courseId: course.id)
      ..sort((a, b) => a.start.compareTo(b.start));
    final tasks =
        agenda.tasks
            .where(
              (t) =>
                  t.courseId == course.id && t.status != TaskStatus.completada,
            )
            .toList()
          ..sort(
            (a, b) =>
                (a.due ?? DateTime(2100)).compareTo(b.due ?? DateTime(2100)),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Horario',
          trailing: TextButton.icon(
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Clase'),
            onPressed: () => showSessionSheet(context, courseId: course.id),
          ),
        ),
        if (sessions.isEmpty)
          Card.outlined(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('Aún sin horario'),
              subtitle: const Text(
                'Agrega los días y horas de clase para verlos en tu agenda y recibir avisos.',
              ),
              onTap: () => showSessionSheet(context, courseId: course.id),
            ),
          )
        else
          Card.outlined(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final s in sessions)
                  ListTile(
                    leading: CircleAvatar(
                      radius: 16,
                      child: Text(weekdayShort[s.weekday - 1]),
                    ),
                    title: Text(weekdayNames[s.weekday - 1]),
                    subtitle: Text(
                      [
                        '${fmtTime(atMinute(now, s.startMinute))} – ${fmtTime(atMinute(now, s.endMinute))}',
                        s.kind.label,
                        if ((s.room.isNotEmpty ? s.room : course.room)
                            .isNotEmpty)
                          s.room.isNotEmpty ? s.room : course.room,
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: () => showSessionSheet(context, existing: s),
                  ),
              ],
            ),
          ),
        SectionHeader(
          'Próximo',
          trailing: TextButton.icon(
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Agregar'),
            onPressed: () => showAddSheet(context, courseId: course.id),
          ),
        ),
        if (events.isEmpty && tasks.isEmpty)
          Text(
            'Sin evaluaciones ni tareas por delante. Anota la fecha del próximo examen '
            'y te avisamos con tiempo.',
            style: theme.textTheme.bodySmall,
          )
        else ...[
          for (final e in events)
            Card.filled(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                leading: Icon(eventIcon(e.kind)),
                title: Text(e.title),
                subtitle: Text(
                  '${e.kind.label} · ${describeWhen(e.start, now, withTime: !e.allDay)}',
                ),
                trailing: CountdownLabel(
                  days: dateOnly(e.start).difference(dateOnly(now)).inDays,
                  urgent: isEvaluation(e.kind),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EventFormScreen(existing: e),
                  ),
                ),
              ),
            ),
          for (final t in tasks)
            TaskTile(task: t, now: now, course: course, showCourse: false),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.auto_stories_outlined, size: 18),
            label: const Text('Planificar estudio'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EventFormScreen(
                  initialKind: EventKind.estudio,
                  initialCourseId: course.id,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Hoy", "Mañana", "5 días".
class CountdownLabel extends StatelessWidget {
  const CountdownLabel({super.key, required this.days, this.urgent = true});
  final int days;

  /// En rojo si falta poco (solo para evaluaciones, no para estudio o reuniones).
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final soon = urgent && days <= 3;
    final text = switch (days) {
      0 => 'Hoy',
      1 => 'Mañana',
      _ => '$days días',
    };
    return Text(
      text,
      style: theme.textTheme.labelLarge?.copyWith(
        color: soon ? theme.colorScheme.error : theme.colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
