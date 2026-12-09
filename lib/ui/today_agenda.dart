import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/agenda.dart';
import '../domain/course_style.dart';
import '../domain/reminders.dart';
import '../providers.dart';
import 'agenda/agenda_screen.dart';
import 'agenda/agenda_tile.dart';
import 'agenda/course_agenda_section.dart';
import 'agenda/event_form_screen.dart';
import 'agenda/task_tile.dart';
import 'common.dart';

/// Tarjeta "Ahora / Siguiente" con la clase en curso o la próxima.
class NowNextCard extends ConsumerWidget {
  const NowNextCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agenda = ref.watch(agendaProvider).value;
    if (agenda == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final remaining = agenda.remainingClassesToday(now);
    final current = remaining.where((i) => !i.start.isAfter(now)).firstOrNull;
    final next =
        remaining.where((i) => i.start.isAfter(now)).firstOrNull ??
        (current == null ? agenda.nextClass(now) : null);

    if (current == null && next == null) {
      return Card.outlined(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.schedule_outlined),
          title: Text(
            agenda.sessions.isEmpty
                ? 'Arma tu horario'
                : 'Sin clases por ahora',
          ),
          subtitle: Text(
            agenda.sessions.isEmpty
                ? 'Agrega tus clases y aquí verás la de ahora y la siguiente.'
                : 'No hay clases en los próximos días.',
          ),
          onTap: agenda.sessions.isEmpty ? () => showAddSheet(context) : null,
        ),
      );
    }

    Widget row(String label, AgendaItem item, {required bool highlight}) {
      final color = courseColor(item.course!.colorIndex);
      final when = highlight
          ? 'Termina a las ${fmtTime(item.end!)}'
          : describeWhen(item.start, now);
      final minutesLeft = item.start.difference(now).inMinutes;
      return InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openAgendaItem(context, ref, item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: highlight
                    ? color
                    : color.withValues(alpha: 0.15),
                foregroundColor: highlight ? Colors.white : color,
                child: Icon(courseIcon(item.course!.iconKey), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      !highlight && minutesLeft >= 0 && minutesLeft < 60
                          ? '$label · en $minutesLeft min'
                          : label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                      ),
                    ),
                    Text(item.title, style: theme.textTheme.titleMedium),
                    Text(
                      [
                        when,
                        if (item.subtitle.isNotEmpty) item.subtitle,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          if (current != null) row('Ahora', current, highlight: true),
          if (current != null && next != null)
            const Divider(height: 1, indent: 12, endIndent: 12),
          if (next != null) row('Siguiente', next, highlight: false),
        ],
      ),
    );
  }
}

/// Lo que queda del día, tareas pendientes y evaluaciones cercanas.
class TodayAgendaSections extends ConsumerWidget {
  const TodayAgendaSections({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agenda = ref.watch(agendaProvider).value;
    if (agenda == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final theme = Theme.of(context);

    // Del día, lo que no es clase (las clases ya están en la tarjeta de arriba)
    // y todavía no pasó.
    final today = agenda
        .itemsOn(now)
        .where(
          (i) =>
              i.kind != AgendaKind.clase &&
              i.kind != AgendaKind.tarea &&
              (i.allDay || (i.end ?? i.start).isAfter(now)),
        )
        .toList();
    final tasks = agenda.pendingTasks(now, days: 7);
    final exams =
        agenda
            .upcomingEvents(now, days: 14)
            .where(
              (e) => isEvaluation(e.kind) && dateOnly(e.start) != dateOnly(now),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (today.isNotEmpty) ...[
          const SectionHeader('Hoy también'),
          _Group([for (final i in today) AgendaTile(item: i, dense: true)]),
        ],
        SectionHeader(
          'Tareas pendientes',
          trailing: tasks.isEmpty
              ? null
              : Text('${tasks.length}', style: theme.textTheme.labelLarge),
        ),
        if (tasks.isEmpty)
          Text('Nada vence esta semana. 🎉', style: theme.textTheme.bodySmall)
        else
          _Group([
            for (final t in tasks.take(6))
              TaskTile(
                task: t,
                now: now,
                course: agenda.courseView(t.courseId)?.course,
              ),
          ]),
        if (exams.isNotEmpty) ...[
          const SectionHeader('Próximas evaluaciones'),
          _Group([
            for (final e in exams)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: Icon(
                  eventIcon(e.kind),
                  color: agenda.courseView(e.courseId) == null
                      ? null
                      : courseColor(
                          agenda.courseView(e.courseId)!.course.colorIndex,
                        ),
                ),
                title: Text(e.title),
                subtitle: Text(
                  [
                    ?agenda.courseView(e.courseId)?.course.name,
                    describeWhen(e.start, now, withTime: !e.allDay),
                  ].join(' · '),
                ),
                trailing: CountdownLabel(
                  days: dateOnly(e.start).difference(dateOnly(now)).inDays,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EventFormScreen(existing: e),
                  ),
                ),
              ),
          ]),
        ],
      ],
    );
  }
}

/// Una lista agrupada en una tarjeta, con separadores finos.
class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0) const Divider(indent: 16, endIndent: 16),
              c,
            ],
          ],
        ),
      ),
    );
  }
}
