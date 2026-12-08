import '../data/database.dart';
import 'academic_snapshot.dart';

enum AgendaKind { clase, evento, tarea, ciclo }

/// Algo que aparece en el calendario un día concreto.
class AgendaItem {
  const AgendaItem({
    required this.kind,
    required this.start,
    required this.title,
    this.end,
    this.allDay = false,
    this.subtitle = '',
    this.course,
    this.session,
    this.event,
    this.task,
    this.cancelled = false,
  });

  final AgendaKind kind;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final String title;
  final String subtitle;
  final Course? course;
  final ClassSession? session;
  final Event? event;
  final Task? task;

  /// Clase que ese día no se dicta.
  final bool cancelled;

  bool get isDone => task?.status == TaskStatus.completada;
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime atMinute(DateTime day, int minute) =>
    DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);

/// Agenda completa: horario, eventos y tareas sobre el estado académico.
class Agenda {
  Agenda({
    required this.snapshot,
    required this.sessions,
    required List<SessionCancellation> cancellations,
    required this.events,
    required this.tasks,
  }) : _cancelled = {
         for (final c in cancellations) (c.sessionId, dateOnly(c.date)),
       };

  final AcademicSnapshot snapshot;
  final List<ClassSession> sessions;
  final List<Event> events;
  final List<Task> tasks;
  final Set<(int, DateTime)> _cancelled;

  late final Map<int, CourseView> _courses = {
    for (final c in snapshot.allCourses) c.course.id: c,
  };

  CourseView? courseView(int? id) => id == null ? null : _courses[id];

  List<ClassSession> sessionsOf(int courseId) =>
      sessions.where((s) => s.courseId == courseId).toList();

  /// ¿Se dicta la clase de este curso el día [day]? Solo cursos en curso y
  /// dentro de las fechas de su ciclo (si el ciclo no tiene fechas, solo si
  /// es el ciclo actual).
  bool _courseRunsOn(CourseView view, DateTime day) {
    if (view.course.status != CourseStatus.enCurso) return false;
    CycleView? cycle;
    for (final c in snapshot.cycles) {
      if (c.cycle.id == view.course.cycleId) cycle = c;
    }
    if (cycle == null) return false;
    final start = cycle.cycle.startDate;
    final end = cycle.cycle.endDate;
    if (start == null || end == null) return cycle.cycle.isCurrent;
    final d = dateOnly(day);
    return !d.isBefore(dateOnly(start)) && !d.isAfter(dateOnly(end));
  }

  String _room(ClassSession s, Course c) => s.room.isNotEmpty ? s.room : c.room;

  /// Todo lo de un día, ordenado: primero lo de todo el día, luego por hora.
  List<AgendaItem> itemsOn(DateTime day) {
    final d = dateOnly(day);
    final items = <AgendaItem>[];

    for (final cv in snapshot.cycles) {
      final cy = cv.cycle;
      if (cy.startDate != null && dateOnly(cy.startDate!) == d) {
        items.add(
          AgendaItem(
            kind: AgendaKind.ciclo,
            start: d,
            allDay: true,
            title: 'Inicio de ${cy.name}',
          ),
        );
      }
      if (cy.endDate != null && dateOnly(cy.endDate!) == d) {
        items.add(
          AgendaItem(
            kind: AgendaKind.ciclo,
            start: d,
            allDay: true,
            title: 'Fin de ${cy.name}',
          ),
        );
      }
    }

    for (final s in sessions) {
      if (s.weekday != d.weekday) continue;
      final view = _courses[s.courseId];
      if (view == null || !_courseRunsOn(view, d)) continue;
      final room = _room(s, view.course);
      items.add(
        AgendaItem(
          kind: AgendaKind.clase,
          start: atMinute(d, s.startMinute),
          end: atMinute(d, s.endMinute),
          title: view.course.name,
          subtitle: [s.kind.label, if (room.isNotEmpty) room].join(' · '),
          course: view.course,
          session: s,
          cancelled: _cancelled.contains((s.id, d)),
        ),
      );
    }

    for (final e in events) {
      if (dateOnly(e.start) != d) continue;
      final course = _courses[e.courseId]?.course;
      items.add(
        AgendaItem(
          kind: AgendaKind.evento,
          start: e.start,
          end: e.end,
          allDay: e.allDay,
          title: e.title,
          subtitle: [
            if (e.title != e.kind.label) e.kind.label,
            ?course?.name,
            if (e.place.isNotEmpty) e.place,
          ].join(' · '),
          course: course,
          event: e,
        ),
      );
    }

    for (final t in tasks) {
      final due = t.due;
      if (due == null || dateOnly(due) != d) continue;
      final course = _courses[t.courseId]?.course;
      items.add(
        AgendaItem(
          kind: AgendaKind.tarea,
          start: due,
          title: t.title,
          subtitle: ['Entrega', ?course?.name].join(' · '),
          course: course,
          task: t,
        ),
      );
    }

    items.sort((a, b) {
      if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
      return a.start.compareTo(b.start);
    });
    return items;
  }

  /// Clases de hoy que todavía no terminan: la de ahora (si hay) y las
  /// siguientes, sin las canceladas.
  List<AgendaItem> remainingClassesToday(DateTime now) => itemsOn(now)
      .where(
        (i) =>
            i.kind == AgendaKind.clase && !i.cancelled && i.end!.isAfter(now),
      )
      .toList();

  /// La próxima clase (de hoy o de los próximos 7 días).
  AgendaItem? nextClass(DateTime now) {
    for (var i = 0; i < 8; i++) {
      final day = dateOnly(now).add(Duration(days: i));
      for (final item in itemsOn(day)) {
        if (item.kind == AgendaKind.clase &&
            !item.cancelled &&
            item.end!.isAfter(now)) {
          return item;
        }
      }
    }
    return null;
  }

  /// Tareas no completadas: vencidas o que vencen en los próximos [days].
  List<Task> pendingTasks(DateTime now, {int days = 7}) {
    final limit = dateOnly(now).add(Duration(days: days + 1));
    return tasks
        .where(
          (t) =>
              t.status != TaskStatus.completada &&
              t.due != null &&
              t.due!.isBefore(limit),
        )
        .toList()
      ..sort((a, b) => a.due!.compareTo(b.due!));
  }

  /// Eventos que empiezan desde [now] en los próximos [days] días.
  List<Event> upcomingEvents(DateTime now, {int days = 14, int? courseId}) {
    final limit = now.add(Duration(days: days));
    return events
        .where(
          (e) =>
              (courseId == null || e.courseId == courseId) &&
              !e.start.isBefore(dateOnly(now)) &&
              e.start.isBefore(limit),
        )
        .toList();
  }
}

/// Lo que cuenta como evaluación (no el estudio, las reuniones, etc.).
bool isEvaluation(EventKind k) => const {
  EventKind.examen,
  EventKind.practica,
  EventKind.exposicion,
  EventKind.entrega,
}.contains(k);
