import 'package:drift/drift.dart';

import 'database.dart';

/// Carga una carrera de ejemplo: 5 ciclos cerrados, el 6.º en curso y
/// 4 por venir. Sirve para ver la app con datos sin escribirlos a mano.
/// [theme] es el tema de color con que queda (por defecto, Bosque).
Future<void> seedDemoData(
  AppDatabase db, {
  String theme = 'bosque',
}) => db.transaction(() async {
  await db.wipe();
  final now = DateTime.now();
  final careerId = await db
      .into(db.careers)
      .insert(
        CareersCompanion.insert(
          studentName: 'María',
          careerName: 'Administración de Empresas',
          university: const Value('Mi universidad'),
          totalCycles: const Value(10),
          totalCredits: const Value(200),
          motto: const Value('Un ciclo a la vez.'),
          expectedGraduation: Value(DateTime(now.year + 2, 12, 15)),
          theme: Value(theme),
        ),
      );

  Future<int> cycle(int n, {bool current = false, bool closed = false}) {
    final start = current
        ? now.subtract(const Duration(days: 7 * 11))
        : DateTime(now.year - 3 + n ~/ 2, n.isOdd ? 3 : 8, 20);
    return db
        .into(db.cycles)
        .insert(
          CyclesCompanion.insert(
            careerId: careerId,
            number: n,
            name: 'Ciclo $n',
            startDate: Value(start),
            endDate: Value(start.add(const Duration(days: 7 * 16))),
            isCurrent: Value(current),
            isClosed: Value(closed),
          ),
        );
  }

  Future<int> course(
    int cycleId,
    String name, {
    int credits = 4,
    int color = 0,
    String icon = 'book',
    CourseStatus status = CourseStatus.aprobado,
    double? finalGrade,
    String teacher = '',
    String room = '',
  }) => db
      .into(db.courses)
      .insert(
        CoursesCompanion.insert(
          cycleId: cycleId,
          name: name,
          credits: Value(credits),
          colorIndex: Value(color),
          iconKey: Value(icon),
          status: Value(status),
          manualFinalGrade: Value(finalGrade),
          teacher: Value(teacher),
          room: Value(room),
        ),
      );

  Future<void> component(
    int courseId,
    String name,
    double weight,
    List<double?> scores, {
    int? count,
    int drop = 0,
    int order = 0,
  }) async {
    final id = await db
        .into(db.gradeComponents)
        .insert(
          GradeComponentsCompanion.insert(
            courseId: courseId,
            name: name,
            weight: weight,
            count: Value(count ?? scores.length),
            dropLowest: Value(drop),
            sortOrder: Value(order),
          ),
        );
    for (var i = 0; i < scores.length; i++) {
      if (scores[i] != null) await db.setGrade(id, i, scores[i]);
    }
  }

  // Ciclos cerrados: solo la nota final de cada curso.
  const past = <List<(String, int, double)>>[
    [
      ('Matemática básica', 5, 14),
      ('Comunicación I', 4, 16),
      ('Introducción a la administración', 4, 15),
      ('Desarrollo personal', 3, 17),
    ],
    [
      ('Matemática para los negocios', 5, 13),
      ('Comunicación II', 4, 15),
      ('Microeconomía', 4, 9),
      ('Contabilidad general', 4, 14),
    ],
    [
      ('Cálculo', 5, 11),
      ('Macroeconomía', 4, 13),
      ('Contabilidad de costos', 4, 15),
      ('Sociología', 3, 16),
      ('Microeconomía', 4, 12),
    ],
    [
      ('Estadística descriptiva', 4, 14),
      ('Marketing', 4, 17),
      ('Derecho empresarial', 4, 13),
      ('Gestión del talento', 4, 16),
    ],
    [
      ('Finanzas I', 4, 12),
      ('Investigación de mercados', 4, 15),
      ('Operaciones', 4, 14),
      ('Ética', 3, 18),
    ],
  ];
  // Nombre → ids de sus intentos, para armar requisitos y repeticiones.
  final ids = <String, List<int>>{};
  for (var i = 0; i < past.length; i++) {
    final id = await cycle(i + 1, closed: true);
    for (var j = 0; j < past[i].length; j++) {
      final (name, credits, grade) = past[i][j];
      final courseId = await course(
        id,
        name,
        credits: credits,
        finalGrade: grade,
        status: grade < 11 ? CourseStatus.desaprobado : CourseStatus.aprobado,
        color: (i + j) % 10,
      );
      ids.putIfAbsent(name, () => []).add(courseId);
    }
  }
  // Microeconomía se desaprobó en el ciclo 2 y se volvió a llevar en el 3.
  for (final attempts in ids.values) {
    for (final retake in attempts.skip(1)) {
      await (db.update(db.courses)..where((c) => c.id.equals(retake))).write(
        CoursesCompanion(retakeOfId: Value(attempts.first)),
      );
    }
  }

  // Ciclo actual.
  final c6 = await cycle(6, current: true);

  final metodologia = await course(
    c6,
    'Metodología de la investigación',
    color: 0,
    icon: 'research',
    status: CourseStatus.enCurso,
    teacher: 'Dra. Rosa Quispe',
    room: 'B-204',
  );
  await component(metodologia, 'Prácticas calificadas', 30, [
    15,
    16,
    14,
    null,
  ], drop: 1);
  await component(metodologia, 'Trabajo parcial', 20, [16], order: 1);
  await component(metodologia, 'Examen parcial', 20, [14], order: 2);
  await component(metodologia, 'Trabajo final', 30, [null], order: 3);

  final estadistica = await course(
    c6,
    'Estadística inferencial',
    color: 1,
    icon: 'chart',
    status: CourseStatus.enCurso,
    teacher: 'Mg. Luis Paredes',
    room: 'A-101',
  );
  await component(estadistica, 'Prácticas calificadas', 30, [
    8,
    10,
    null,
  ], count: 3);
  await component(estadistica, 'Examen parcial', 30, [9], order: 1);
  await component(estadistica, 'Examen final', 40, [null], order: 2);

  final ingles = await course(
    c6,
    'Inglés V',
    credits: 3,
    color: 3,
    icon: 'language',
    status: CourseStatus.enCurso,
    teacher: 'Ms. Anne Torres',
    room: 'Virtual',
  );
  await component(ingles, 'Participación', 20, [17]);
  await component(ingles, 'Quizzes', 30, [15, 13, 12, null], drop: 1, order: 1);
  await component(ingles, 'Examen final', 50, [null], order: 2);

  final finanzas = await course(
    c6,
    'Finanzas II',
    color: 2,
    icon: 'money',
    status: CourseStatus.enCurso,
    teacher: 'Mg. Carlos Rojas',
    room: 'C-310',
  );
  await component(finanzas, 'Controles de lectura', 20, [12, 11]);
  await component(finanzas, 'Examen parcial', 35, [10], order: 1);
  await component(finanzas, 'Examen final', 45, [null], order: 2);

  final marketing = await course(
    c6,
    'Marketing digital',
    color: 4,
    icon: 'talk',
    status: CourseStatus.enCurso,
    teacher: 'Lic. Paola Díaz',
    room: 'Lab 3',
  );
  await component(marketing, 'Proyecto', 50, [null]);
  await component(marketing, 'Exposición grupal', 20, [null], order: 1);
  await component(marketing, 'Examen final', 30, [null], order: 2);

  // Horario semanal del ciclo actual.
  Future<void> session(
    int courseId,
    int weekday,
    int startHour,
    int endHour, {
    SessionKind kind = SessionKind.presencial,
    String room = '',
    int startMin = 0,
    int endMin = 0,
  }) => db
      .into(db.classSessions)
      .insert(
        ClassSessionsCompanion.insert(
          courseId: courseId,
          weekday: weekday,
          startMinute: startHour * 60 + startMin,
          endMinute: endHour * 60 + endMin,
          kind: Value(kind),
          room: Value(room),
        ),
      );

  await session(metodologia, DateTime.monday, 8, 10);
  await session(
    metodologia,
    DateTime.wednesday,
    8,
    10,
    kind: SessionKind.practica,
  );
  await session(estadistica, DateTime.tuesday, 10, 12);
  await session(
    estadistica,
    DateTime.thursday,
    10,
    12,
    kind: SessionKind.laboratorio,
    room: 'Lab 2',
  );
  await session(finanzas, DateTime.tuesday, 15, 17);
  await session(finanzas, DateTime.friday, 15, 17);
  await session(marketing, DateTime.thursday, 14, 16);
  await session(
    marketing,
    DateTime.saturday,
    9,
    12,
    kind: SessionKind.practica,
  );
  for (final d in [DateTime.monday, DateTime.wednesday, DateTime.friday]) {
    await session(
      ingles,
      d,
      19,
      20,
      endMin: 30,
      kind: SessionKind.virtual,
      room: 'Zoom',
    );
  }

  // Eventos y tareas alrededor de hoy.
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(int days, int hour, [int minute = 0]) =>
      today.add(Duration(days: days, hours: hour, minutes: minute));

  // Los exámenes y exposiciones caen de lunes a viernes.
  DateTime weekday(int days, int hour) {
    var d = at(days, hour);
    while (d.weekday > DateTime.friday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  Future<void> event(
    String title,
    EventKind kind,
    DateTime start, {
    int? courseId,
    DateTime? end,
    bool allDay = false,
    String place = '',
    String notes = '',
  }) => db
      .into(db.events)
      .insert(
        EventsCompanion.insert(
          title: title,
          kind: kind,
          courseId: Value(courseId),
          start: start,
          end: Value(end),
          allDay: Value(allDay),
          place: Value(place),
          notes: Value(notes),
        ),
      );

  await event(
    'Reunión del grupo de marketing',
    EventKind.reunion,
    at(1, 18),
    end: at(1, 19),
    courseId: marketing,
    place: 'Zoom',
  );
  await event(
    'Repasar pruebas de hipótesis',
    EventKind.estudio,
    at(2, 16),
    end: at(2, 18),
    courseId: estadistica,
    place: 'Biblioteca',
  );
  await event(
    'Exposición del proyecto',
    EventKind.exposicion,
    weekday(3, 14),
    end: weekday(3, 16),
    courseId: marketing,
    place: 'Lab 3',
  );
  await event(
    'Examen final de Estadística',
    EventKind.examen,
    weekday(5, 10),
    end: weekday(5, 12),
    courseId: estadistica,
    place: 'A-101',
    notes: 'Entra: intervalos de confianza, pruebas de hipótesis y regresión.',
  );
  await event(
    'Examen final de Finanzas',
    EventKind.examen,
    weekday(12, 15),
    end: weekday(12, 17),
    courseId: finanzas,
    place: 'C-310',
  );
  await event(
    'Matrícula del ciclo 7',
    EventKind.matricula,
    at(40, 0),
    allDay: true,
  );

  Future<void> task(
    String title,
    DateTime? due, {
    int? courseId,
    TaskPriority priority = TaskPriority.media,
    TaskStatus status = TaskStatus.pendiente,
    bool group = false,
    String description = '',
  }) => db
      .into(db.tasks)
      .insert(
        TasksCompanion.insert(
          title: title,
          courseId: Value(courseId),
          due: Value(due),
          priority: Value(priority),
          status: Value(status),
          isGroupWork: Value(group),
          description: Value(description),
          completedAt: Value(
            status == TaskStatus.completada ? at(-4, 20) : null,
          ),
        ),
      );

  await task(
    'Subir ejercicios de la unidad 8',
    at(-1, 23, 59),
    courseId: ingles,
  );
  await task(
    'Informe de análisis de ratios',
    at(1, 23, 59),
    courseId: finanzas,
    priority: TaskPriority.alta,
  );
  await task('Leer el capítulo 7', at(2, 20), courseId: estadistica);
  await task(
    'Avance del proyecto',
    at(3, 12),
    courseId: marketing,
    status: TaskStatus.enProceso,
    group: true,
    description:
        'Con Ana, Diego y Lucía. Me toca el análisis de la competencia.',
  );
  await task(
    'Trabajo final de investigación',
    at(10, 23, 59),
    courseId: metodologia,
    priority: TaskPriority.alta,
    status: TaskStatus.enProceso,
  );
  await task(
    'Práctica 2 de Estadística',
    at(-5, 23, 59),
    courseId: estadistica,
    status: TaskStatus.completada,
  );
  await task(
    'Comprar calculadora científica',
    null,
    priority: TaskPriority.baja,
  );

  // Estudio: temas, tarjetas, horas de los últimos días y hábitos.
  Future<int> topic(
    int courseId,
    String title,
    TopicStatus status, {
    String notes = '',
    String links = '',
    int order = 0,
  }) => db
      .into(db.topics)
      .insert(
        TopicsCompanion.insert(
          courseId: courseId,
          title: title,
          status: Value(status),
          notes: Value(notes),
          links: Value(links),
          sortOrder: Value(order),
        ),
      );

  final intervalos = await topic(
    estadistica,
    'Intervalos de confianza',
    TopicStatus.dominado,
    notes:
        'IC = media ± z · σ/√n. Con σ desconocida y n < 30 se usa t de '
        'Student con n − 1 grados de libertad.',
    order: 1,
  );
  final hipotesis = await topic(
    estadistica,
    'Pruebas de hipótesis',
    TopicStatus.estudiando,
    notes:
        'H0 siempre lleva el igual. Si p < α se rechaza H0.\n'
        'Error tipo I: rechazar H0 siendo verdadera (α).\n'
        'Error tipo II: no rechazarla siendo falsa (β).',
    links: 'youtube.com/watch?v=demo-hipotesis',
    order: 2,
  );
  await topic(
    estadistica,
    'Regresión lineal simple',
    TopicStatus.pendiente,
    order: 3,
  );
  final ratios = await topic(
    finanzas,
    'Ratios de liquidez',
    TopicStatus.estudiando,
    notes: 'Razón corriente = activo corriente / pasivo corriente.',
    order: 1,
  );
  await topic(finanzas, 'VAN y TIR', TopicStatus.pendiente, order: 2);
  await topic(
    marketing,
    'Las 4 P del marketing',
    TopicStatus.dominado,
    order: 1,
  );

  Future<void> card(
    int courseId,
    int? topicId,
    String front,
    String back, {
    int? dueInDays,
    int interval = 0,
    int reps = 0,
  }) => db
      .into(db.flashcards)
      .insert(
        FlashcardsCompanion.insert(
          courseId: Value(courseId),
          topicId: Value(topicId),
          front: front,
          back: back,
          intervalDays: Value(interval),
          repetitions: Value(reps),
          due: Value(dueInDays == null ? null : at(dueInDays, 6)),
          lastReviewed: Value(
            dueInDays == null ? null : at(dueInDays - interval, 20),
          ),
        ),
      );

  await card(
    estadistica,
    hipotesis,
    '¿Qué significa un p-valor menor que α?',
    'Que se rechaza la hipótesis nula.',
    dueInDays: 0,
    interval: 3,
    reps: 2,
  );
  await card(
    estadistica,
    hipotesis,
    'Error tipo I',
    'Rechazar H0 cuando es verdadera. Su probabilidad es α.',
    dueInDays: -1,
    interval: 1,
    reps: 1,
  );
  await card(
    estadistica,
    hipotesis,
    'Error tipo II',
    'No rechazar H0 cuando es falsa. Su probabilidad es β.',
  );
  await card(
    estadistica,
    intervalos,
    '¿Cuándo se usa la t de Student en un intervalo?',
    'Cuando σ es desconocida y la muestra es pequeña (n < 30).',
    dueInDays: 6,
    interval: 8,
    reps: 3,
  );
  await card(
    finanzas,
    ratios,
    'Razón corriente',
    'Activo corriente / pasivo corriente.',
    dueInDays: 0,
    interval: 1,
    reps: 1,
  );
  await card(
    finanzas,
    ratios,
    'Prueba ácida',
    '(Activo corriente − inventarios) / pasivo corriente.',
  );

  Future<void> study(
    int? courseId,
    int daysAgo,
    int hour,
    int minutes, {
    int? topicId,
    bool pomodoro = true,
    String note = '',
  }) => db
      .into(db.studySessions)
      .insert(
        StudySessionsCompanion.insert(
          courseId: Value(courseId),
          topicId: Value(topicId),
          start: at(-daysAgo, hour),
          minutes: minutes,
          isPomodoro: Value(pomodoro),
          note: Value(note),
        ),
      );

  await study(estadistica, 1, 19, 50, topicId: hipotesis);
  await study(finanzas, 1, 21, 25, topicId: ratios);
  await study(estadistica, 2, 17, 75, topicId: intervalos, pomodoro: false);
  await study(marketing, 3, 16, 45, note: 'Preparar la exposición');
  await study(finanzas, 4, 20, 25);
  await study(ingles, 5, 18, 30, pomodoro: false, note: 'Listening');
  await study(estadistica, 6, 10, 50, topicId: intervalos);

  Future<void> habit(
    String name,
    String icon,
    int target,
    List<int> done,
  ) async {
    final id = await db
        .into(db.habits)
        .insert(
          HabitsCompanion.insert(
            name: name,
            iconKey: Value(icon),
            targetPerWeek: Value(target),
          ),
        );
    for (final daysAgo in done) {
      await db.setHabitDone(id, at(-daysAgo, 0), true);
    }
  }

  await habit('Repasar tarjetas', 'cards', 7, [1, 2, 3, 5]);
  await habit('Estudiar sin el celular', 'phone', 5, [1, 2, 4]);
  await habit('Dormir 7 horas', 'sleep', 7, [0, 1, 3, 4, 5]);

  // Ciclos por venir.
  const future = <List<(String, int)>>[
    [
      ('Finanzas corporativas', 4),
      ('Planeamiento estratégico', 4),
      ('Negocios internacionales', 4),
    ],
    [('Gestión de proyectos', 4), ('Seminario de tesis I', 4)],
    [('Seminario de tesis II', 4), ('Emprendimiento', 4)],
    [('Taller de tesis', 5), ('Prácticas preprofesionales', 6)],
  ];
  for (var i = 0; i < future.length; i++) {
    final id = await cycle(7 + i);
    for (var j = 0; j < future[i].length; j++) {
      final (name, credits) = future[i][j];
      ids[name] = [
        await course(
          id,
          name,
          credits: credits,
          status: CourseStatus.pendiente,
          color: (i + j + 5) % 10,
        ),
      ];
    }
  }

  // Requisitos de la malla.
  ids['Metodología de la investigación'] = [metodologia];
  ids['Estadística inferencial'] = [estadistica];
  ids['Finanzas II'] = [finanzas];
  ids['Marketing digital'] = [marketing];
  const requirements = <String, List<String>>{
    'Matemática para los negocios': ['Matemática básica'],
    'Comunicación II': ['Comunicación I'],
    'Cálculo': ['Matemática para los negocios'],
    'Contabilidad de costos': ['Contabilidad general'],
    'Estadística descriptiva': ['Cálculo'],
    'Finanzas I': ['Contabilidad de costos'],
    'Investigación de mercados': ['Marketing'],
    'Estadística inferencial': ['Estadística descriptiva'],
    'Finanzas II': ['Finanzas I'],
    'Marketing digital': ['Marketing'],
    'Finanzas corporativas': ['Finanzas II'],
    'Planeamiento estratégico': ['Introducción a la administración'],
    'Negocios internacionales': ['Macroeconomía'],
    'Gestión de proyectos': ['Planeamiento estratégico'],
    'Seminario de tesis I': [
      'Metodología de la investigación',
      'Estadística inferencial',
    ],
    'Seminario de tesis II': ['Seminario de tesis I'],
    'Emprendimiento': ['Planeamiento estratégico'],
    'Taller de tesis': ['Seminario de tesis II'],
  };
  for (final MapEntry(:key, :value) in requirements.entries) {
    await db.setPrerequisites(ids[key]!.first, {
      for (final r in value) ids[r]!.first,
    });
  }
  await (db.update(db.courses)
        ..where((c) => c.id.equals(ids['Prácticas preprofesionales']!.first)))
      .write(const CoursesCompanion(minCredits: Value(150)));
});
