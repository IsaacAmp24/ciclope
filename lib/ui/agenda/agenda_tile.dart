import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/agenda.dart';
import '../../domain/course_style.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../courses/course_detail_screen.dart';
import 'event_form_screen.dart';
import 'task_form_screen.dart';

IconData agendaIcon(AgendaItem item) => switch (item.kind) {
  AgendaKind.clase => Icons.school_outlined,
  AgendaKind.tarea => Icons.assignment_outlined,
  AgendaKind.ciclo => Icons.flag_outlined,
  AgendaKind.evento => eventIcon(item.event!.kind),
};

IconData eventIcon(EventKind k) => switch (k) {
  EventKind.examen => Icons.quiz_outlined,
  EventKind.practica => Icons.edit_note,
  EventKind.exposicion => Icons.co_present_outlined,
  EventKind.entrega => Icons.upload_file_outlined,
  EventKind.reunion => Icons.groups_outlined,
  EventKind.matricula => Icons.how_to_reg_outlined,
  EventKind.estudio => Icons.auto_stories_outlined,
  EventKind.otro => Icons.event_outlined,
};

Color agendaColor(BuildContext context, AgendaItem item) => item.course != null
    ? courseColor(item.course!.colorIndex)
    : Theme.of(context).colorScheme.primary;

/// Fila de la agenda: hora, barra de color del curso, título y detalle.
class AgendaTile extends ConsumerWidget {
  const AgendaTile({super.key, required this.item, this.dense = false});
  final AgendaItem item;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = agendaColor(context, item);
    final muted = item.cancelled || item.isDone;
    final time = item.allDay
        ? 'Todo el día'
        : item.end == null
        ? fmtTime(item.start)
        : '${fmtTime(item.start)}\n${fmtTime(item.end!)}';
    final titleStyle =
        (dense ? theme.textTheme.bodyMedium : theme.textTheme.titleSmall)
            ?.copyWith(
              decoration: muted ? TextDecoration.lineThrough : null,
              color: muted ? theme.colorScheme.onSurfaceVariant : null,
            );
    final subtitle = item.cancelled
        ? 'No hay clase · ${item.subtitle}'
        : item.subtitle;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openAgendaItem(context, ref, item),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: dense ? 4 : 8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  time,
                  style: theme.textTheme.labelSmall,
                  textAlign: TextAlign.right,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: muted ? color.withValues(alpha: 0.35) : color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(item.title, style: titleStyle),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(agendaIcon(item), size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Qué pasa al tocar algo de la agenda.
Future<void> openAgendaItem(
  BuildContext context,
  WidgetRef ref,
  AgendaItem item,
) async {
  switch (item.kind) {
    case AgendaKind.evento:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EventFormScreen(existing: item.event),
        ),
      );
    case AgendaKind.tarea:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TaskFormScreen(existing: item.task),
        ),
      );
    case AgendaKind.clase:
      await _classSheet(context, ref, item);
    case AgendaKind.ciclo:
      break;
  }
}

Future<void> _classSheet(BuildContext context, WidgetRef ref, AgendaItem item) {
  final db = ref.read(databaseProvider);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              item.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(
              '${describeWhen(item.start, DateTime.now())} · ${item.subtitle}',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Ver curso'),
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CourseDetailScreen(courseId: item.course!.id),
                ),
              );
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.event_busy_outlined),
            title: const Text('No hay clase este día'),
            subtitle: const Text('Feriado, docente ausente… No te avisaremos.'),
            value: item.cancelled,
            onChanged: (v) async {
              await db.setSessionCancelled(item.session!.id, item.start, v);
              if (context.mounted) Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('Planificar estudio de este curso'),
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EventFormScreen(
                    initialKind: EventKind.estudio,
                    initialCourseId: item.course!.id,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
