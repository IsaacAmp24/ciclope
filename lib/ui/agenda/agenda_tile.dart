import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/agenda.dart';
import '../../domain/course_style.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../theme/app_theme.dart';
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
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;
    final color = agendaColor(context, item);
    final off = item.cancelled || item.isDone;
    final titleStyle = w(text.bodyMedium, 600).copyWith(
      decoration: off ? TextDecoration.lineThrough : null,
      color: off ? muted : null,
    );
    final subtitle = item.cancelled
        ? 'No hay clase · ${item.subtitle}'
        : item.subtitle;

    return InkWell(
      onTap: () => openAgendaItem(context, ref, item),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: dense ? 10 : 12,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: off ? 0.07 : 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                agendaIcon(item),
                size: 19,
                color: off ? color.withValues(alpha: 0.5) : color,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: titleStyle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(color: muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (item.allDay)
              Text(
                'Todo el día',
                style: text.labelSmall?.copyWith(color: muted),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    fmtTime(item.start),
                    style: text.labelLarge?.copyWith(color: off ? muted : null),
                  ),
                  if (item.end != null)
                    Text(
                      fmtTime(item.end!),
                      style: text.labelSmall?.copyWith(color: muted),
                    ),
                ],
              ),
          ],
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
