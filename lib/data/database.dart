import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// Estado de un curso dentro de la malla.
enum CourseStatus {
  pendiente('Pendiente'),
  enCurso('En curso'),
  aprobado('Aprobado'),
  desaprobado('Desaprobado'),
  retirado('Retirado');

  const CourseStatus(this.label);
  final String label;
}

/// Datos de la carrera y del estudiante. Hay una sola fila.
class Careers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get studentName => text()();
  TextColumn get university => text().withDefault(const Constant(''))();
  TextColumn get careerName => text()();
  IntColumn get totalCycles => integer().withDefault(const Constant(10))();
  IntColumn get totalCredits => integer().withDefault(const Constant(200))();
  RealColumn get passingGrade => real().withDefault(const Constant(11))();
  BoolColumn get roundFinal => boolean().withDefault(const Constant(true))();
  TextColumn get motto => text().withDefault(const Constant(''))();
  DateTimeColumn get expectedGraduation => dateTime().nullable()();

  // Recordatorios (fase 2). 0 = apagado.
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Minutos antes de cada clase.
  IntColumn get classReminderMinutes =>
      integer().withDefault(const Constant(30))();

  /// Días antes de exámenes, exposiciones y demás eventos, separados por
  /// coma. Por ejemplo "1,3": un aviso un día antes y otro tres días antes.
  TextColumn get eventReminderDays =>
      text().withDefault(const Constant('1,3'))();

  /// Horas antes de que venza una tarea.
  IntColumn get taskReminderHours =>
      integer().withDefault(const Constant(24))();

  /// Minuto del día (desde las 00:00) del resumen diario. Null = apagado.
  IntColumn get dailySummaryMinute =>
      integer().nullable().withDefault(const Constant(7 * 60))();

  /// Tema de color elegido en Perfil (ver AppThemeKey). Esquema 5.
  TextColumn get theme => text().withDefault(const Constant('bosque'))();

  // Estudio (fase 4).
  /// Meta de estudio por semana, en minutos.
  IntColumn get weeklyStudyGoalMinutes =>
      integer().withDefault(const Constant(300))();
  IntColumn get pomodoroMinutes => integer().withDefault(const Constant(25))();
  IntColumn get breakMinutes => integer().withDefault(const Constant(5))();
}

class Cycles extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get careerId =>
      integer().references(Careers, #id, onDelete: KeyAction.cascade)();
  IntColumn get number => integer()();
  TextColumn get name => text()();
  DateTimeColumn get startDate => dateTime().nullable()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get isCurrent => boolean().withDefault(const Constant(false))();
  BoolColumn get isClosed => boolean().withDefault(const Constant(false))();
}

class Courses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cycleId =>
      integer().references(Cycles, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get code => text().withDefault(const Constant(''))();
  IntColumn get credits => integer().withDefault(const Constant(3))();
  IntColumn get colorIndex => integer().withDefault(const Constant(0))();
  TextColumn get iconKey => text().withDefault(const Constant('book'))();
  TextColumn get status =>
      textEnum<CourseStatus>().withDefault(const Constant('enCurso'))();
  TextColumn get teacher => text().withDefault(const Constant(''))();
  TextColumn get teacherEmail => text().withDefault(const Constant(''))();
  TextColumn get room => text().withDefault(const Constant(''))();

  /// Nota final escrita a mano (cursos de ciclos pasados sin detalle).
  RealColumn get manualFinalGrade => real().nullable()();

  // Malla (fase 5).
  /// Si es otra vez un curso que ya se llevó, el primer intento. Todos los
  /// intentos apuntan al primero, que es el que guarda los requisitos.
  IntColumn get retakeOfId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Créditos aprobados que se necesitan para llevarlo (0 = ninguno).
  IntColumn get minCredits => integer().withDefault(const Constant(0))();
}

/// "Para llevar [courseId] hay que aprobar [requiresId]". Ambos son el primer
/// intento de cada curso.
class CoursePrerequisites extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();
  IntColumn get requiresId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {courseId, requiresId},
  ];
}

/// Un componente de la fórmula de notas: "Prácticas 30%, 4 notas,
/// se elimina la más baja".
class GradeComponents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  RealColumn get weight => real()();
  IntColumn get count => integer().withDefault(const Constant(1))();
  IntColumn get dropLowest => integer().withDefault(const Constant(0))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Una nota dentro de un componente. [slot] va de 0 a count - 1.
class Grades extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get componentId =>
      integer().references(GradeComponents, #id, onDelete: KeyAction.cascade)();
  IntColumn get slot => integer()();
  RealColumn get score => real().nullable()();
  DateTimeColumn get date => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {componentId, slot},
  ];
}

/// Modalidad de una clase del horario.
enum SessionKind {
  presencial('Clase presencial'),
  virtual('Clase virtual'),
  practica('Práctica'),
  laboratorio('Laboratorio');

  const SessionKind(this.label);
  final String label;
}

/// Una clase que se repite cada semana: "Estadística, martes 10:30-12:00".
class ClassSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();

  /// 1 = lunes … 7 = domingo (como DateTime.weekday).
  IntColumn get weekday => integer()();

  /// Minutos desde las 00:00.
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
  TextColumn get kind =>
      textEnum<SessionKind>().withDefault(const Constant('presencial'))();

  /// Aula de esta clase; si está vacía se usa la del curso.
  TextColumn get room => text().withDefault(const Constant(''))();
}

/// Días en que una clase no se dicta (feriado, docente ausente…).
class SessionCancellations extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(ClassSessions, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get date => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {sessionId, date},
  ];
}

enum EventKind {
  examen('Examen'),
  practica('Práctica calificada'),
  exposicion('Exposición'),
  entrega('Entrega'),
  reunion('Reunión grupal'),
  matricula('Matrícula'),
  estudio('Estudio personal'),
  otro('Otro');

  const EventKind(this.label);
  final String label;
}

/// Un evento con fecha: examen, exposición, reunión, matrícula, estudio…
class Events extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get kind => textEnum<EventKind>()();
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.cascade,
  )();
  DateTimeColumn get start => dateTime()();
  DateTimeColumn get end => dateTime().nullable()();
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  TextColumn get place => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

enum TaskPriority {
  baja('Baja'),
  media('Media'),
  alta('Alta');

  const TaskPriority(this.label);
  final String label;
}

enum TaskStatus {
  pendiente('Pendiente'),
  enProceso('En proceso'),
  completada('Completada');

  const TaskStatus(this.label);
  final String label;
}

class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.cascade,
  )();
  DateTimeColumn get due => dateTime().nullable()();
  TextColumn get priority =>
      textEnum<TaskPriority>().withDefault(const Constant('media'))();
  TextColumn get status =>
      textEnum<TaskStatus>().withDefault(const Constant('pendiente'))();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get isGroupWork => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

enum TopicStatus {
  pendiente('Por estudiar'),
  estudiando('Estudiando'),
  dominado('Dominado');

  const TopicStatus(this.label);
  final String label;
}

/// Un tema de un curso (lo que entra al examen), con apuntes y enlaces a
/// materiales.
class Topics extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get status =>
      textEnum<TopicStatus>().withDefault(const Constant('pendiente'))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// Enlaces o nombres de archivos, uno por línea.
  TextColumn get links => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Un rato de estudio: un pomodoro o algo registrado a mano.
class StudySessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get topicId => integer().nullable().references(
    Topics,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get start => dateTime()();
  IntColumn get minutes => integer()();
  BoolColumn get isPomodoro => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().withDefault(const Constant(''))();
}

/// Tarjeta de memorización con repaso espaciado.
class Flashcards extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get topicId => integer().nullable().references(
    Topics,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get front => text()();
  TextColumn get back => text()();

  /// Factor de facilidad (SM-2): cuánto crece el intervalo en cada acierto.
  RealColumn get ease => real().withDefault(const Constant(2.5))();
  IntColumn get intervalDays => integer().withDefault(const Constant(0))();
  IntColumn get repetitions => integer().withDefault(const Constant(0))();
  IntColumn get lapses => integer().withDefault(const Constant(0))();

  /// Cuándo toca repasarla. Null = nueva, todavía sin repasar.
  DateTimeColumn get due => dateTime().nullable()();
  DateTimeColumn get lastReviewed => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Un hábito: "Leer 20 minutos", "Repasar tarjetas"…
class Habits extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get iconKey => text().withDefault(const Constant('check'))();

  /// Cuántos días por semana (1 a 7).
  IntColumn get targetPerWeek => integer().withDefault(const Constant(7))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Un día en que se cumplió un hábito.
class HabitChecks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get habitId =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get day => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {habitId, day},
  ];
}

@DriftDatabase(
  tables: [
    Careers,
    Cycles,
    Courses,
    GradeComponents,
    Grades,
    ClassSessions,
    SessionCancellations,
    Events,
    Tasks,
    Topics,
    StudySessions,
    Flashcards,
    Habits,
    HabitChecks,
    CoursePrerequisites,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'ciclope'));

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // Fase 2: horario, agenda, tareas y recordatorios.
        await m.addColumn(careers, careers.notificationsEnabled);
        await m.addColumn(careers, careers.classReminderMinutes);
        await m.addColumn(careers, careers.eventReminderDays);
        await m.addColumn(careers, careers.taskReminderHours);
        await m.addColumn(careers, careers.dailySummaryMinute);
        await m.createTable(classSessions);
        await m.createTable(sessionCancellations);
        await m.createTable(events);
        await m.createTable(tasks);
      }
      if (from < 3) {
        // Fase 4: estudio.
        await m.addColumn(careers, careers.weeklyStudyGoalMinutes);
        await m.addColumn(careers, careers.pomodoroMinutes);
        await m.addColumn(careers, careers.breakMinutes);
        await m.createTable(topics);
        await m.createTable(studySessions);
        await m.createTable(flashcards);
        await m.createTable(habits);
        await m.createTable(habitChecks);
      }
      if (from < 4) {
        // Fase 5: malla con requisitos e intentos.
        await m.addColumn(courses, courses.retakeOfId);
        await m.addColumn(courses, courses.minCredits);
        await m.createTable(coursePrerequisites);
      }
      if (from < 5) {
        // Rediseño: tema de color.
        await m.addColumn(careers, careers.theme);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  // ---------- Carrera ----------

  Stream<Career?> watchCareer() =>
      (select(careers)..limit(1)).watchSingleOrNull();

  Future<int> saveCareer(CareersCompanion data) async {
    if (data.id.present) {
      await (update(
        careers,
      )..where((c) => c.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(careers).insert(data);
  }

  // ---------- Ciclos ----------

  Stream<List<Cycle>> watchCycles() =>
      (select(cycles)..orderBy([(c) => OrderingTerm.asc(c.number)])).watch();

  Future<int> saveCycle(CyclesCompanion data) async {
    if (data.id.present) {
      await (update(
        cycles,
      )..where((c) => c.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(cycles).insert(data);
  }

  /// Marca un ciclo como el actual (solo puede haber uno).
  Future<void> setCurrentCycle(int cycleId) => transaction(() async {
    await update(cycles).write(const CyclesCompanion(isCurrent: Value(false)));
    await (update(cycles)..where((c) => c.id.equals(cycleId))).write(
      const CyclesCompanion(isCurrent: Value(true)),
    );
  });

  Future<void> deleteCycle(int id) =>
      (delete(cycles)..where((c) => c.id.equals(id))).go();

  // ---------- Cursos ----------

  Stream<List<Course>> watchAllCourses() =>
      (select(courses)..orderBy([(c) => OrderingTerm.asc(c.name)])).watch();

  Stream<Course?> watchCourse(int id) =>
      (select(courses)..where((c) => c.id.equals(id))).watchSingleOrNull();

  Future<int> saveCourse(CoursesCompanion data) async {
    if (data.id.present) {
      await (update(
        courses,
      )..where((c) => c.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(courses).insert(data);
  }

  /// Borra un curso. Si era el primer intento de otros, el siguiente intento
  /// pasa a ser el primero y se queda con los requisitos.
  Future<void> deleteCourse(int id) => transaction(() async {
    final retakes =
        await (select(courses)
              ..where((c) => c.retakeOfId.equals(id))
              ..orderBy([(c) => OrderingTerm.asc(c.id)]))
            .get();
    if (retakes.isNotEmpty) {
      final heir = retakes.first.id;
      await (update(courses)..where((c) => c.id.equals(heir))).write(
        const CoursesCompanion(retakeOfId: Value(null)),
      );
      await (update(courses)..where((c) => c.retakeOfId.equals(id))).write(
        CoursesCompanion(retakeOfId: Value(heir)),
      );
      for (final r in await (select(
        coursePrerequisites,
      )..where((p) => p.courseId.equals(id) | p.requiresId.equals(id))).get()) {
        final course = r.courseId == id ? heir : r.courseId;
        final requires = r.requiresId == id ? heir : r.requiresId;
        if (course != requires) {
          await into(coursePrerequisites).insert(
            CoursePrerequisitesCompanion.insert(
              courseId: course,
              requiresId: requires,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
    }
    await (delete(courses)..where((c) => c.id.equals(id))).go();
  });

  /// Crea otro intento de un curso en [cycleId], con la misma fórmula de
  /// notas (sin las notas).
  Future<int> retakeCourse(Course original, int cycleId, CourseStatus status) =>
      transaction(() async {
        final id = await into(courses).insert(
          CoursesCompanion.insert(
            cycleId: cycleId,
            name: original.name,
            code: Value(original.code),
            credits: Value(original.credits),
            colorIndex: Value(original.colorIndex),
            iconKey: Value(original.iconKey),
            status: Value(status),
            retakeOfId: Value(original.retakeOfId ?? original.id),
          ),
        );
        final comps = await (select(
          gradeComponents,
        )..where((c) => c.courseId.equals(original.id))).get();
        for (final c in comps) {
          await into(gradeComponents).insert(
            GradeComponentsCompanion.insert(
              courseId: id,
              name: c.name,
              weight: c.weight,
              count: Value(c.count),
              dropLowest: Value(c.dropLowest),
              sortOrder: Value(c.sortOrder),
            ),
          );
        }
        return id;
      });

  /// Marca [courseId] como otro intento de [firstId] (o lo desmarca con
  /// null). Sus requisitos pasan al primer intento.
  Future<void> linkRetake(int courseId, int? firstId) => transaction(() async {
    if (firstId != null) {
      for (final r in await (select(
        coursePrerequisites,
      )..where((p) => p.courseId.equals(courseId))).get()) {
        if (r.requiresId != firstId) {
          await into(coursePrerequisites).insert(
            CoursePrerequisitesCompanion.insert(
              courseId: firstId,
              requiresId: r.requiresId,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
      await (delete(
        coursePrerequisites,
      )..where((p) => p.courseId.equals(courseId))).go();
      await (update(coursePrerequisites)
            ..where((p) => p.requiresId.equals(courseId)))
          .write(CoursePrerequisitesCompanion(requiresId: Value(firstId)));
      // Los intentos que colgaban de este pasan a colgar del primero.
      await (update(courses)..where((c) => c.retakeOfId.equals(courseId)))
          .write(CoursesCompanion(retakeOfId: Value(firstId)));
    }
    await (update(courses)..where((c) => c.id.equals(courseId))).write(
      CoursesCompanion(retakeOfId: Value(firstId)),
    );
  });

  // ---------- Requisitos ----------

  Stream<List<CoursePrerequisite>> watchPrerequisites() =>
      select(coursePrerequisites).watch();

  /// Reemplaza los requisitos de un curso (ids del primer intento).
  Future<void> setPrerequisites(
    int courseId,
    Set<int> requires, {
    int? minCredits,
  }) => transaction(() async {
    await (delete(
      coursePrerequisites,
    )..where((p) => p.courseId.equals(courseId))).go();
    for (final r in requires) {
      if (r == courseId) continue;
      await into(coursePrerequisites).insert(
        CoursePrerequisitesCompanion.insert(courseId: courseId, requiresId: r),
        mode: InsertMode.insertOrIgnore,
      );
    }
    if (minCredits != null) {
      await (update(courses)..where((c) => c.id.equals(courseId))).write(
        CoursesCompanion(minCredits: Value(minCredits)),
      );
    }
  });

  // ---------- Fórmula de notas ----------

  Stream<List<GradeComponent>> watchAllComponents() => (select(
    gradeComponents,
  )..orderBy([(c) => OrderingTerm.asc(c.sortOrder)])).watch();

  Stream<List<Grade>> watchAllGrades() => select(grades).watch();

  Future<int> saveComponent(GradeComponentsCompanion data) async {
    if (data.id.present) {
      await (update(
        gradeComponents,
      )..where((c) => c.id.equals(data.id.value))).write(data);
      // Si se reduce la cantidad de notas, se borran las que sobran.
      if (data.count.present) {
        await (delete(grades)..where(
              (g) =>
                  g.componentId.equals(data.id.value) &
                  g.slot.isBiggerOrEqualValue(data.count.value),
            ))
            .go();
      }
      return data.id.value;
    }
    return into(gradeComponents).insert(data);
  }

  Future<void> deleteComponent(int id) =>
      (delete(gradeComponents)..where((c) => c.id.equals(id))).go();

  /// Guarda o borra (score = null) la nota de un casillero.
  Future<void> setGrade(int componentId, int slot, double? score) async {
    if (score == null) {
      await (delete(grades)..where(
            (g) => g.componentId.equals(componentId) & g.slot.equals(slot),
          ))
          .go();
      return;
    }
    await into(grades).insert(
      GradesCompanion.insert(
        componentId: componentId,
        slot: slot,
        score: Value(score),
        date: Value(DateTime.now()),
      ),
      onConflict: DoUpdate(
        (_) =>
            GradesCompanion(score: Value(score), date: Value(DateTime.now())),
        target: [grades.componentId, grades.slot],
      ),
    );
  }

  // ---------- Horario ----------

  Stream<List<ClassSession>> watchSessions() =>
      (select(classSessions)..orderBy([
            (s) => OrderingTerm.asc(s.weekday),
            (s) => OrderingTerm.asc(s.startMinute),
          ]))
          .watch();

  Stream<List<SessionCancellation>> watchCancellations() =>
      select(sessionCancellations).watch();

  Future<int> saveSession(ClassSessionsCompanion data) async {
    if (data.id.present) {
      await (update(
        classSessions,
      )..where((s) => s.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(classSessions).insert(data);
  }

  Future<void> deleteSession(int id) =>
      (delete(classSessions)..where((s) => s.id.equals(id))).go();

  /// Marca (o desmarca) que una clase no se dicta un día.
  Future<void> setSessionCancelled(
    int sessionId,
    DateTime day,
    bool cancelled,
  ) {
    final date = DateTime(day.year, day.month, day.day);
    if (cancelled) {
      return into(sessionCancellations).insert(
        SessionCancellationsCompanion.insert(sessionId: sessionId, date: date),
        mode: InsertMode.insertOrIgnore,
      );
    }
    return (delete(
      sessionCancellations,
    )..where((c) => c.sessionId.equals(sessionId) & c.date.equals(date))).go();
  }

  // ---------- Eventos ----------

  Stream<List<Event>> watchEvents() =>
      (select(events)..orderBy([(e) => OrderingTerm.asc(e.start)])).watch();

  Future<int> saveEvent(EventsCompanion data) async {
    if (data.id.present) {
      await (update(
        events,
      )..where((e) => e.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(events).insert(data);
  }

  Future<void> deleteEvent(int id) =>
      (delete(events)..where((e) => e.id.equals(id))).go();

  // ---------- Tareas ----------

  Stream<List<Task>> watchTasks() =>
      (select(tasks)..orderBy([(t) => OrderingTerm.asc(t.due)])).watch();

  Future<int> saveTask(TasksCompanion data) async {
    if (data.id.present) {
      await (update(
        tasks,
      )..where((t) => t.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(tasks).insert(data);
  }

  Future<void> setTaskStatus(int id, TaskStatus status) =>
      (update(tasks)..where((t) => t.id.equals(id))).write(
        TasksCompanion(
          status: Value(status),
          completedAt: Value(
            status == TaskStatus.completada ? DateTime.now() : null,
          ),
        ),
      );

  Future<void> deleteTask(int id) =>
      (delete(tasks)..where((t) => t.id.equals(id))).go();

  // ---------- Estudio ----------

  Stream<List<Topic>> watchTopics() =>
      (select(topics)..orderBy([
            (t) => OrderingTerm.asc(t.courseId),
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.id),
          ]))
          .watch();

  Future<int> saveTopic(TopicsCompanion data) async {
    final stamped = data.copyWith(updatedAt: Value(DateTime.now()));
    if (data.id.present) {
      await (update(
        topics,
      )..where((t) => t.id.equals(data.id.value))).write(stamped);
      return data.id.value;
    }
    return into(topics).insert(stamped);
  }

  Future<void> deleteTopic(int id) =>
      (delete(topics)..where((t) => t.id.equals(id))).go();

  Stream<List<StudySession>> watchStudySessions() => (select(
    studySessions,
  )..orderBy([(s) => OrderingTerm.desc(s.start)])).watch();

  Future<int> saveStudySession(StudySessionsCompanion data) async {
    if (data.id.present) {
      await (update(
        studySessions,
      )..where((s) => s.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(studySessions).insert(data);
  }

  Future<void> deleteStudySession(int id) =>
      (delete(studySessions)..where((s) => s.id.equals(id))).go();

  Stream<List<Flashcard>> watchFlashcards() =>
      (select(flashcards)..orderBy([(f) => OrderingTerm.asc(f.id)])).watch();

  Future<int> saveFlashcard(FlashcardsCompanion data) async {
    if (data.id.present) {
      await (update(
        flashcards,
      )..where((f) => f.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(flashcards).insert(data);
  }

  Future<void> deleteFlashcard(int id) =>
      (delete(flashcards)..where((f) => f.id.equals(id))).go();

  Stream<List<Habit>> watchHabits() =>
      (select(habits)..orderBy([
            (h) => OrderingTerm.asc(h.sortOrder),
            (h) => OrderingTerm.asc(h.id),
          ]))
          .watch();

  Stream<List<HabitCheck>> watchHabitChecks() => select(habitChecks).watch();

  Future<int> saveHabit(HabitsCompanion data) async {
    if (data.id.present) {
      await (update(
        habits,
      )..where((h) => h.id.equals(data.id.value))).write(data);
      return data.id.value;
    }
    return into(habits).insert(data);
  }

  Future<void> deleteHabit(int id) =>
      (delete(habits)..where((h) => h.id.equals(id))).go();

  /// Marca o desmarca un hábito en un día.
  Future<void> setHabitDone(int habitId, DateTime day, bool done) {
    final date = DateTime(day.year, day.month, day.day);
    if (done) {
      return into(habitChecks).insert(
        HabitChecksCompanion.insert(habitId: habitId, day: date),
        mode: InsertMode.insertOrIgnore,
      );
    }
    return (delete(
      habitChecks,
    )..where((c) => c.habitId.equals(habitId) & c.day.equals(date))).go();
  }

  /// Borra todo (útil para reemplazar los datos de ejemplo).
  Future<void> wipe() => transaction(() async {
    for (final t in allTables.toList().reversed) {
      await delete(t).go();
    }
  });
}
