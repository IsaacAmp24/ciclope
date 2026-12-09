import '../data/database.dart';
import 'academic_snapshot.dart';
import 'agenda.dart';
import 'spaced_repetition.dart';

/// Lunes de la semana de [d].
DateTime weekStart(DateTime d) =>
    dateOnly(d).subtract(Duration(days: d.weekday - 1));

/// Un examen (o entrega, exposición…) que se viene y cómo vas con ese curso.
class StudyPriority {
  const StudyPriority({
    required this.event,
    required this.course,
    required this.daysLeft,
    required this.minutesLast7Days,
    required this.pendingTopics,
    required this.totalTopics,
    required this.dueCards,
  });

  final Event event;
  final CourseView course;
  final int daysLeft;
  final int minutesLast7Days;
  final int pendingTopics;
  final int totalTopics;
  final int dueCards;
}

class HabitWeek {
  const HabitWeek({
    required this.habit,
    required this.days,
    required this.doneToday,
  });

  final Habit habit;

  /// Lunes a domingo de esta semana: si se cumplió.
  final List<bool> days;
  final bool doneToday;

  int get count => days.where((d) => d).length;
  bool get reached => count >= habit.targetPerWeek;
}

/// Todo lo de estudio, con la agenda al lado para cruzarlo con los exámenes.
class StudyData {
  StudyData({
    required this.agenda,
    required this.topics,
    required this.sessions,
    required this.cards,
    required this.habits,
    required this.checks,
  });

  final Agenda agenda;
  final List<Topic> topics;

  /// De la más reciente a la más antigua.
  final List<StudySession> sessions;
  final List<Flashcard> cards;
  final List<Habit> habits;
  final List<HabitCheck> checks;

  Career? get career => agenda.snapshot.career;
  int get weeklyGoal => career?.weeklyStudyGoalMinutes ?? 300;

  CourseView? courseView(int? id) => agenda.courseView(id);

  /// Cursos que se están llevando (para elegir en el pomodoro).
  List<Course> get currentCourses => [
    for (final c
        in agenda.snapshot.currentCycle?.courses ?? const <CourseView>[])
      if (c.course.status == CourseStatus.enCurso) c.course,
  ];

  // ---------- Tiempo ----------

  int minutesBetween(DateTime from, DateTime to, {int? courseId}) => sessions
      .where(
        (s) =>
            !s.start.isBefore(from) &&
            s.start.isBefore(to) &&
            (courseId == null || s.courseId == courseId),
      )
      .fold(0, (sum, s) => sum + s.minutes);

  int minutesOn(DateTime day, {int? courseId}) => minutesBetween(
    dateOnly(day),
    dateOnly(day).add(const Duration(days: 1)),
    courseId: courseId,
  );

  int minutesThisWeek(DateTime now, {int? courseId}) => minutesBetween(
    weekStart(now),
    weekStart(now).add(const Duration(days: 7)),
    courseId: courseId,
  );

  int totalMinutes({int? courseId}) => sessions
      .where((s) => courseId == null || s.courseId == courseId)
      .fold(0, (sum, s) => sum + s.minutes);

  /// Minutos por día, de lunes a domingo de esta semana.
  List<int> weekDays(DateTime now) => [
    for (var i = 0; i < 7; i++)
      minutesOn(weekStart(now).add(Duration(days: i))),
  ];

  /// Minutos de esta semana por curso (null = sin curso), de más a menos.
  List<(int?, int)> weekByCourse(DateTime now) {
    final from = weekStart(now);
    final to = from.add(const Duration(days: 7));
    final totals = <int?, int>{};
    for (final s in sessions) {
      if (s.start.isBefore(from) || !s.start.isBefore(to)) continue;
      totals[s.courseId] = (totals[s.courseId] ?? 0) + s.minutes;
    }
    return totals.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Días seguidos estudiando. Si hoy todavía no estudiaste, cuenta hasta
  /// ayer (la racha sigue viva hasta que termine el día).
  int streak(DateTime now) {
    final days = {for (final s in sessions) dateOnly(s.start)};
    var day = dateOnly(now);
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(day)) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  // ---------- Tarjetas ----------

  List<Flashcard> dueCards(DateTime now, {int? courseId, int? topicId}) =>
      cards
          .where(
            (c) =>
                isDue(c, now) &&
                (courseId == null || c.courseId == courseId) &&
                (topicId == null || c.topicId == topicId),
          )
          .toList()
        // Primero las que ya se vieron (no olvidarlas), luego las nuevas.
        ..sort((a, b) {
          if ((a.due == null) != (b.due == null)) return a.due == null ? 1 : -1;
          return (a.due ?? a.createdAt).compareTo(b.due ?? b.createdAt);
        });

  List<Flashcard> cardsOf({int? courseId, int? topicId}) => cards
      .where(
        (c) =>
            (courseId == null || c.courseId == courseId) &&
            (topicId == null || c.topicId == topicId),
      )
      .toList();

  /// Próximo examen del curso, para no programar tarjetas para después.
  DateTime? nextExamOf(int? courseId, DateTime now) {
    if (courseId == null) return null;
    final exams =
        agenda.events
            .where(
              (e) =>
                  e.courseId == courseId &&
                  isEvaluation(e.kind) &&
                  dateOnly(e.start).isAfter(dateOnly(now)),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    return exams.firstOrNull?.start;
  }

  // ---------- Temas ----------

  List<Topic> topicsOf(int courseId) =>
      topics.where((t) => t.courseId == courseId).toList();

  /// Busca en temas (título, apuntes, enlaces) y tarjetas.
  ({List<Topic> topics, List<Flashcard> cards}) search(String query) {
    final q = _fold(query.trim());
    if (q.isEmpty) return (topics: const [], cards: const []);
    bool has(String s) => _fold(s).contains(q);
    return (
      topics: topics
          .where((t) => has(t.title) || has(t.notes) || has(t.links))
          .toList(),
      cards: cards.where((c) => has(c.front) || has(c.back)).toList(),
    );
  }

  // ---------- Hábitos ----------

  List<HabitWeek> habitWeeks(DateTime now) {
    final start = weekStart(now);
    final today = dateOnly(now);
    return [
      for (final h in habits.where((h) => !h.archived))
        () {
          final days = {
            for (final c in checks.where((c) => c.habitId == h.id))
              dateOnly(c.day),
          };
          return HabitWeek(
            habit: h,
            days: [
              for (var i = 0; i < 7; i++)
                days.contains(start.add(Duration(days: i))),
            ],
            doneToday: days.contains(today),
          );
        }(),
    ];
  }

  // ---------- Prioridades ----------

  /// Evaluaciones de los próximos [days] días con cómo vas en cada curso.
  List<StudyPriority> priorities(DateTime now, {int days = 14}) {
    final weekAgo = dateOnly(now).subtract(const Duration(days: 6));
    final result = <StudyPriority>[];
    for (final e in agenda.upcomingEvents(now, days: days)) {
      if (!isEvaluation(e.kind)) continue;
      if ((e.end ?? e.start).isBefore(now) && !e.allDay) continue;
      final cv = courseView(e.courseId);
      if (cv == null) continue;
      final ts = topicsOf(cv.course.id);
      result.add(
        StudyPriority(
          event: e,
          course: cv,
          daysLeft: dateOnly(e.start).difference(dateOnly(now)).inDays,
          minutesLast7Days: minutesBetween(
            weekAgo,
            now.add(const Duration(minutes: 1)),
            courseId: cv.course.id,
          ),
          pendingTopics: ts
              .where((t) => t.status != TopicStatus.dominado)
              .length,
          totalTopics: ts.length,
          dueCards: dueCards(now, courseId: cv.course.id).length,
        ),
      );
    }
    return result..sort((a, b) => a.event.start.compareTo(b.event.start));
  }
}

/// "1 h 20 min", "45 min", "3 h".
String fmtMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// "Exposición del proyecto de Marketing digital", pero solo "Examen final
/// de Finanzas" si el título ya nombra el curso (Finanzas II).
String withCourse(String title, String course) {
  final t = _fold(title);
  final named = _fold(course)
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.length > 3)
      .any((w) => RegExp('\\b$w\\b').hasMatch(t));
  return named ? title : '$title de $course';
}

/// Minúsculas y sin tildes, para buscar "estadistica" y encontrar "Estadística".
String _fold(String s) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ';
  const to = 'aeiouunaeiouun';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase();
}
