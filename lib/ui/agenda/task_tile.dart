import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../domain/reminders.dart';
import '../../providers.dart';
import '../theme/app_theme.dart';
import 'task_form_screen.dart';

/// Una tarea con su casilla para marcarla como hecha.
class TaskTile extends ConsumerWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.now,
    this.course,
    this.showCourse = true,
  });

  final Task task;
  final Course? course;
  final DateTime now;
  final bool showCourse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = task.status == TaskStatus.completada;
    final due = task.due;
    final overdue = !done && due != null && due.isBefore(now);
    final details = [
      if (showCourse && course != null) course!.name,
      if (due != null)
        overdue
            ? 'Venció ${describeWhen(due, now)}'
            : 'Vence ${describeWhen(due, now)}',
      if (task.status == TaskStatus.enProceso) 'En proceso',
      if (task.isGroupWork) 'Grupal',
    ];

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 6, right: 16),
      leading: Checkbox(
        value: done,
        onChanged: (v) => ref
            .read(databaseProvider)
            .setTaskStatus(
              task.id,
              v == true ? TaskStatus.completada : TaskStatus.pendiente,
            ),
      ),
      title: Text(
        task.title,
        style: w(theme.textTheme.bodyMedium, 600).copyWith(
          decoration: done ? TextDecoration.lineThrough : null,
          color: done ? scheme.onSurfaceVariant : null,
        ),
      ),
      subtitle: details.isEmpty
          ? null
          : Text(
              details.join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: overdue ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (task.priority == TaskPriority.alta && !done)
            Tooltip(
              message: 'Prioridad alta',
              child: Icon(Icons.priority_high, size: 18, color: scheme.error),
            ),
          if (course != null)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: courseColor(course!.colorIndex),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => TaskFormScreen(existing: task)),
      ),
    );
  }
}
