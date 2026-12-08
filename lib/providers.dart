import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';
import 'domain/academic_snapshot.dart';
import 'domain/agenda.dart';
import 'domain/curriculum.dart';
import 'domain/history.dart';
import 'domain/study.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final _careerProvider = StreamProvider<Career?>(
  (ref) => ref.watch(databaseProvider).watchCareer(),
);
final _cyclesProvider = StreamProvider<List<Cycle>>(
  (ref) => ref.watch(databaseProvider).watchCycles(),
);
final _coursesProvider = StreamProvider<List<Course>>(
  (ref) => ref.watch(databaseProvider).watchAllCourses(),
);
final _componentsProvider = StreamProvider<List<GradeComponent>>(
  (ref) => ref.watch(databaseProvider).watchAllComponents(),
);
final _gradesProvider = StreamProvider<List<Grade>>(
  (ref) => ref.watch(databaseProvider).watchAllGrades(),
);

/// Todo el estado académico calculado. Se recalcula cuando cambia
/// cualquier tabla (los datos de un estudiante son pocos, así que es barato).
final snapshotProvider = Provider<AsyncValue<AcademicSnapshot>>((ref) {
  final career = ref.watch(_careerProvider);
  final cycles = ref.watch(_cyclesProvider);
  final courses = ref.watch(_coursesProvider);
  final components = ref.watch(_componentsProvider);
  final grades = ref.watch(_gradesProvider);

  final all = [career, cycles, courses, components, grades];
  for (final a in all) {
    if (a.hasError) return AsyncValue.error(a.error!, a.stackTrace!);
  }
  if (all.any((a) => !a.hasValue)) return const AsyncValue.loading();

  return AsyncValue.data(
    AcademicSnapshot.build(
      career: career.value,
      cycles: cycles.value!,
      courses: courses.value!,
      components: components.value!,
      grades: grades.value!,
    ),
  );
});

final _sessionsProvider = StreamProvider<List<ClassSession>>(
  (ref) => ref.watch(databaseProvider).watchSessions(),
);
final _cancellationsProvider = StreamProvider<List<SessionCancellation>>(
  (ref) => ref.watch(databaseProvider).watchCancellations(),
);
final _eventsProvider = StreamProvider<List<Event>>(
  (ref) => ref.watch(databaseProvider).watchEvents(),
);
final _tasksProvider = StreamProvider<List<Task>>(
  (ref) => ref.watch(databaseProvider).watchTasks(),
);

/// Horario, eventos y tareas sobre el estado académico.
final agendaProvider = Provider<AsyncValue<Agenda>>((ref) {
  final snapshot = ref.watch(snapshotProvider);
  final sessions = ref.watch(_sessionsProvider);
  final cancellations = ref.watch(_cancellationsProvider);
  final events = ref.watch(_eventsProvider);
  final tasks = ref.watch(_tasksProvider);

  final all = <AsyncValue<Object?>>[
    snapshot,
    sessions,
    cancellations,
    events,
    tasks,
  ];
  for (final a in all) {
    if (a.hasError) return AsyncValue.error(a.error!, a.stackTrace!);
  }
  if (all.any((a) => !a.hasValue)) return const AsyncValue.loading();

  return AsyncValue.data(
    Agenda(
      snapshot: snapshot.value!,
      sessions: sessions.value!,
      cancellations: cancellations.value!,
      events: events.value!,
      tasks: tasks.value!,
    ),
  );
});

final _topicsProvider = StreamProvider<List<Topic>>(
  (ref) => ref.watch(databaseProvider).watchTopics(),
);
final _studySessionsProvider = StreamProvider<List<StudySession>>(
  (ref) => ref.watch(databaseProvider).watchStudySessions(),
);
final _flashcardsProvider = StreamProvider<List<Flashcard>>(
  (ref) => ref.watch(databaseProvider).watchFlashcards(),
);
final _habitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(databaseProvider).watchHabits(),
);
final _habitChecksProvider = StreamProvider<List<HabitCheck>>(
  (ref) => ref.watch(databaseProvider).watchHabitChecks(),
);

/// Temas, horas, tarjetas y hábitos, junto con la agenda.
final studyProvider = Provider<AsyncValue<StudyData>>((ref) {
  final agenda = ref.watch(agendaProvider);
  final topics = ref.watch(_topicsProvider);
  final sessions = ref.watch(_studySessionsProvider);
  final cards = ref.watch(_flashcardsProvider);
  final habits = ref.watch(_habitsProvider);
  final checks = ref.watch(_habitChecksProvider);

  final all = <AsyncValue<Object?>>[
    agenda,
    topics,
    sessions,
    cards,
    habits,
    checks,
  ];
  for (final a in all) {
    if (a.hasError) return AsyncValue.error(a.error!, a.stackTrace!);
  }
  if (all.any((a) => !a.hasValue)) return const AsyncValue.loading();

  return AsyncValue.data(
    StudyData(
      agenda: agenda.value!,
      topics: topics.value!,
      sessions: sessions.value!,
      cards: cards.value!,
      habits: habits.value!,
      checks: checks.value!,
    ),
  );
});

final _prerequisitesProvider = StreamProvider<List<CoursePrerequisite>>(
  (ref) => ref.watch(databaseProvider).watchPrerequisites(),
);

/// La malla: cursos con sus intentos y requisitos.
final curriculumProvider = Provider<AsyncValue<Curriculum>>((ref) {
  final snapshot = ref.watch(snapshotProvider);
  final prerequisites = ref.watch(_prerequisitesProvider);
  for (final a in <AsyncValue<Object?>>[snapshot, prerequisites]) {
    if (a.hasError) return AsyncValue.error(a.error!, a.stackTrace!);
  }
  if (!snapshot.hasValue || !prerequisites.hasValue) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(
    Curriculum.build(snapshot.value!, prerequisites.value!),
  );
});

/// El historial, ciclo por ciclo.
final historyProvider = Provider<AsyncValue<AcademicHistory>>(
  (ref) => ref
      .watch(curriculumProvider)
      .whenData((c) => AcademicHistory.build(c.snapshot, c)),
);
