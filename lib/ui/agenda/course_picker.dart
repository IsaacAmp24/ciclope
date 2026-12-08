import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../providers.dart';

/// Desplegable de curso: los cursos que se están llevando (y el ya elegido,
/// aunque sea de otro ciclo). "Sin curso" = null.
class CoursePicker extends ConsumerWidget {
  const CoursePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowNone = true,
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final bool allowNone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(snapshotProvider).value;
    final courses = <Course>[
      if (s != null)
        for (final c in s.allCourses)
          if (c.course.status == CourseStatus.enCurso || c.course.id == value)
            c.course,
    ];
    return DropdownButtonFormField<int?>(
      initialValue: courses.any((c) => c.id == value) ? value : null,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Curso'),
      validator: (v) => !allowNone && v == null ? 'Elige un curso' : null,
      items: [
        if (allowNone)
          const DropdownMenuItem<int?>(value: null, child: Text('Sin curso')),
        for (final c in courses)
          DropdownMenuItem<int?>(
            value: c.id,
            child: Row(
              children: [
                Icon(
                  courseIcon(c.iconKey),
                  size: 18,
                  color: courseColor(c.colorIndex),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(c.name, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

Future<TimeOfDay?> pickTime(BuildContext context, TimeOfDay initial) =>
    showTimePicker(context: context, initialTime: initial);

DateTime withTime(DateTime day, TimeOfDay t) =>
    DateTime(day.year, day.month, day.day, t.hour, t.minute);
