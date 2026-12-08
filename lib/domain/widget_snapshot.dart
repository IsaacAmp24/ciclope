import '../data/database.dart';
import 'agenda.dart';
import 'course_style.dart';

/// Lo que necesita el widget de la pantalla de inicio, ya resuelto.
///
/// El widget no puede abrir la base: lee este JSON que la app le deja. Va una
/// lista de clases de los próximos días (y no solo "la siguiente") para que el
/// widget pase de una clase a otra solo, aunque la app no se abra en todo el día.
/// Las fechas van en milisegundos desde 1970, hora local del teléfono.
Map<String, Object?> buildWidgetSnapshot(Agenda? agenda, DateTime now) {
  final career = agenda?.snapshot.career;
  if (agenda == null || career == null) {
    return {'v': 1, 'generatedAt': now.millisecondsSinceEpoch, 'ready': false};
  }

  final classes = <Map<String, Object?>>[];
  for (var i = 0; i < 8 && classes.length < 40; i++) {
    final day = dateOnly(now).add(Duration(days: i));
    for (final item in agenda.itemsOn(day)) {
      if (item.kind != AgendaKind.clase ||
          item.cancelled ||
          !item.end!.isAfter(now)) {
        continue;
      }
      final room = item.session?.room ?? '';
      classes.add({
        'title': item.title,
        'start': item.start.millisecondsSinceEpoch,
        'end': item.end!.millisecondsSinceEpoch,
        'place': room.isNotEmpty ? room : (item.course?.room ?? ''),
        'color': courseColor(item.course?.colorIndex ?? 0).toARGB32(),
      });
    }
  }

  final evals =
      agenda
          .upcomingEvents(now, days: 30)
          .where((e) => isEvaluation(e.kind))
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  final tasks =
      agenda.tasks
          .where((t) => t.status != TaskStatus.completada && t.due != null)
          .toList()
        ..sort((a, b) => a.due!.compareTo(b.due!));

  return {
    'v': 1,
    'generatedAt': now.millisecondsSinceEpoch,
    'ready': true,
    'classes': classes,
    'evals': [
      for (final e in evals.take(5))
        {
          'title': e.title,
          'course': agenda.courseView(e.courseId)?.course.name ?? '',
          'kind': e.kind.label,
          'at': e.start.millisecondsSinceEpoch,
          'allDay': e.allDay,
        },
    ],
    'tasks': [
      for (final t in tasks.take(40))
        {'title': t.title, 'due': t.due!.millisecondsSinceEpoch},
    ],
  };
}
