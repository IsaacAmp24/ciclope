import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mi_vida_universitaria/data/database.dart';
import 'package:mi_vida_universitaria/domain/academic_snapshot.dart';
import 'package:mi_vida_universitaria/domain/agenda.dart';
import 'package:mi_vida_universitaria/domain/reminders.dart';

/// intl separa "a. m." con espacios no separables; los normalizamos.
String plain(String s) => s.replaceAll(RegExp('[\u00a0\u202f]'), ' ');

/// Martes 8 de diciembre de 2026, 9:00.
final now = DateTime(2026, 12, 8, 9);

Future<Agenda> loadAgenda(AppDatabase db) async {
  final snapshot = AcademicSnapshot.build(
    career: await db.watchCareer().first,
    cycles: await db.watchCycles().first,
    courses: await db.watchAllCourses().first,
    components: await db.watchAllComponents().first,
    grades: await db.watchAllGrades().first,
  );
  return Agenda(
    snapshot: snapshot,
    sessions: await db.watchSessions().first,
    cancellations: await db.watchCancellations().first,
    events: await db.watchEvents().first,
    tasks: await db.watchTasks().first,
  );
}

void main() {
  late AppDatabase db;
  late int courseId;
  late int sessionId;

  setUpAll(() => initializeDateFormatting('es'));

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final careerId = await db.saveCareer(
      CareersCompanion.insert(studentName: 'Ana', careerName: 'Derecho'),
    );
    final cycleId = await db.saveCycle(
      CyclesCompanion.insert(
        careerId: careerId,
        number: 3,
        name: 'Ciclo 3',
        isCurrent: const Value(true),
        startDate: Value(DateTime(2026, 9, 22)),
        endDate: Value(DateTime(2027, 1, 12)),
      ),
    );
    courseId = await db.saveCourse(
      CoursesCompanion.insert(
        cycleId: cycleId,
        name: 'Estadística',
        room: const Value('A-101'),
      ),
    );
    // Martes 10:30 a 12:00.
    sessionId = await db.saveSession(
      ClassSessionsCompanion.insert(
        courseId: courseId,
        weekday: DateTime.tuesday,
        startMinute: 10 * 60 + 30,
        endMinute: 12 * 60,
      ),
    );
  });

  tearDown(() => db.close());

  group('Agenda', () {
    test('la clase aparece los martes dentro del ciclo', () async {
      final agenda = await loadAgenda(db);
      final tue = agenda.itemsOn(now);
      expect(tue, hasLength(1));
      expect(tue.single.title, 'Estadística');
      expect(tue.single.start, DateTime(2026, 12, 8, 10, 30));
      expect(tue.single.subtitle, 'Clase presencial · A-101');
      expect(agenda.itemsOn(DateTime(2026, 12, 9)), isEmpty);
      // Después del fin de ciclo ya no hay clases.
      expect(agenda.itemsOn(DateTime(2027, 1, 19)), isEmpty);
    });

    test('un curso que no está en curso no tiene clases', () async {
      await db.saveCourse(
        CoursesCompanion(
          id: Value(courseId),
          status: const Value(CourseStatus.aprobado),
        ),
      );
      final agenda = await loadAgenda(db);
      expect(agenda.itemsOn(now), isEmpty);
    });

    test('una clase cancelada se marca y no cuenta como siguiente', () async {
      await db.setSessionCancelled(sessionId, now, true);
      final agenda = await loadAgenda(db);
      expect(agenda.itemsOn(now).single.cancelled, isTrue);
      expect(agenda.nextClass(now)!.start, DateTime(2026, 12, 15, 10, 30));
      await db.setSessionCancelled(sessionId, now, false);
      expect((await loadAgenda(db)).itemsOn(now).single.cancelled, isFalse);
    });

    test(
      'el inicio y fin de ciclo aparecen como eventos de todo el día',
      () async {
        final agenda = await loadAgenda(db);
        final end = agenda.itemsOn(DateTime(2027, 1, 12));
        expect(end.first.title, 'Fin de Ciclo 3');
        expect(end.first.allDay, isTrue);
      },
    );

    test(
      'tareas pendientes: vencidas y de la semana, sin completadas',
      () async {
        await db.saveTask(
          TasksCompanion.insert(
            title: 'Vencida',
            due: Value(DateTime(2026, 12, 7, 23, 59)),
          ),
        );
        await db.saveTask(
          TasksCompanion.insert(
            title: 'Esta semana',
            due: Value(DateTime(2026, 12, 10, 18)),
          ),
        );
        await db.saveTask(
          TasksCompanion.insert(
            title: 'Lejana',
            due: Value(DateTime(2027, 1, 30)),
          ),
        );
        final hecha = await db.saveTask(
          TasksCompanion.insert(
            title: 'Hecha',
            due: Value(DateTime(2026, 12, 9)),
          ),
        );
        await db.setTaskStatus(hecha, TaskStatus.completada);
        final agenda = await loadAgenda(db);
        expect(agenda.pendingTasks(now).map((t) => t.title), [
          'Vencida',
          'Esta semana',
        ]);
      },
    );
  });

  group('Recordatorios', () {
    const onlyClasses = ReminderSettings(
      eventDays: [],
      taskHours: 0,
      dailySummaryMinute: null,
    );

    test('aviso 30 minutos antes de la clase', () async {
      final plan = planReminders(await loadAgenda(db), onlyClasses, now);
      expect(plan.first.at, DateTime(2026, 12, 8, 10));
      expect(plan.first.title, 'Tu clase de Estadística empieza en 30 minutos');
      expect(plan.first.body, 'Clase presencial · A-101');
      // 14 días desde el martes 8 a las 9:00: hoy y el 15. La del 22 a las
      // 10:00 queda fuera y se programa en la siguiente reprogramación.
      expect(plan, hasLength(2));
    });

    test('sin avisos de clases si la anticipación es 0', () async {
      const off = ReminderSettings(
        classMinutes: 0,
        eventDays: [],
        taskHours: 0,
        dailySummaryMinute: null,
      );
      expect(planReminders(await loadAgenda(db), off, now), isEmpty);
    });

    test('una clase cancelada no avisa', () async {
      await db.setSessionCancelled(sessionId, now, true);
      final plan = planReminders(await loadAgenda(db), onlyClasses, now);
      expect(plan.first.at, DateTime(2026, 12, 15, 10));
    });

    test('examen: "mañana tienes un examen" y "faltan 3 días"', () async {
      await db.saveEvent(
        EventsCompanion.insert(
          title: 'Examen final',
          kind: EventKind.examen,
          courseId: Value(courseId),
          start: DateTime(2026, 12, 18, 10),
        ),
      );
      const s = ReminderSettings(
        classMinutes: 0,
        eventDays: [1, 3],
        taskHours: 0,
        dailySummaryMinute: null,
      );
      final plan = planReminders(await loadAgenda(db), s, now);
      expect(plan, hasLength(2));
      expect(plan[0].at, DateTime(2026, 12, 15, 8));
      expect(plan[0].title, 'Faltan 3 días');
      expect(
        plan[0].body,
        startsWith('Examen final de Estadística · el viernes 18'),
      );
      expect(plan[1].at, DateTime(2026, 12, 17, 8));
      expect(plan[1].title, 'Mañana tienes un examen');
      expect(
        plain(plan[1].body),
        'Examen final de Estadística a las 10:00 a. m.',
      );
    });

    test('un aviso que ya pasó no se programa', () async {
      await db.saveEvent(
        EventsCompanion.insert(
          title: 'Exposición',
          kind: EventKind.exposicion,
          start: DateTime(2026, 12, 9, 15),
        ),
      );
      const s = ReminderSettings(
        classMinutes: 0,
        eventDays: [1, 3],
        taskHours: 0,
        dailySummaryMinute: null,
      );
      // "1 día antes" = hoy 8:00, ya pasó; "3 días antes" también.
      expect(planReminders(await loadAgenda(db), s, now), isEmpty);
    });

    test('tarea: aviso 24 horas antes; completada no avisa', () async {
      await db.saveTask(
        TasksCompanion.insert(
          title: 'Informe académico',
          due: Value(DateTime(2026, 12, 9, 23, 59)),
        ),
      );
      final done = await db.saveTask(
        TasksCompanion.insert(
          title: 'Lectura',
          due: Value(DateTime(2026, 12, 10, 12)),
        ),
      );
      await db.setTaskStatus(done, TaskStatus.completada);
      const s = ReminderSettings(
        classMinutes: 0,
        eventDays: [],
        taskHours: 24,
        dailySummaryMinute: null,
      );
      final plan = planReminders(await loadAgenda(db), s, now);
      expect(plan.single.at, DateTime(2026, 12, 8, 23, 59));
      expect(plan.single.title, 'Tarea pendiente: Informe académico');
      expect(plain(plan.single.body), 'Vence mañana a las 11:59 p. m.');
    });

    test('resumen diario solo los días con algo', () async {
      const s = ReminderSettings(
        classMinutes: 0,
        eventDays: [],
        taskHours: 0,
        dailySummaryMinute: 7 * 60,
      );
      final plan = planReminders(await loadAgenda(db), s, now);
      // Hoy a las 7:00 ya pasó: quedan los dos martes siguientes.
      expect(plan.map((p) => p.at), [
        DateTime(2026, 12, 15, 7),
        DateTime(2026, 12, 22, 7),
      ]);
      expect(plan.first.body, 'Hoy: 1 clase');
    });

    test('el resumen cuenta las tarjetas ya vistas que tocan', () async {
      Flashcard card(int id, DateTime? due) => Flashcard(
        id: id,
        front: 'P$id',
        back: 'R',
        ease: 2.5,
        intervalDays: 1,
        repetitions: 1,
        lapses: 0,
        due: due,
        createdAt: now,
      );
      const s = ReminderSettings(
        classMinutes: 0,
        eventDays: [],
        taskHours: 0,
        dailySummaryMinute: 8 * 60,
      );
      final plan = planReminders(
        await loadAgenda(db),
        s,
        now.subtract(const Duration(hours: 2)),
        cards: [
          card(1, DateTime(2026, 12, 7)), // atrasada
          card(2, DateTime(2026, 12, 8, 18)), // hoy más tarde
          card(3, DateTime(2026, 12, 9, 6)), // mañana
          card(4, null), // nueva: no apura
        ],
      );
      expect(plan[0].at, DateTime(2026, 12, 8, 8));
      expect(plan[0].body, 'Hoy: 1 clase · 2 tarjetas por repasar');
      expect(plan[1].at, DateTime(2026, 12, 9, 8));
      expect(plan[1].body, 'Hoy: 3 tarjetas por repasar');
    });

    test('nunca más de 60 avisos y siempre en orden', () async {
      for (var wd = 1; wd <= 7; wd++) {
        for (var h = 7; h < 19; h += 2) {
          await db.saveSession(
            ClassSessionsCompanion.insert(
              courseId: courseId,
              weekday: wd,
              startMinute: h * 60,
              endMinute: h * 60 + 90,
            ),
          );
        }
      }
      final plan = planReminders(
        await loadAgenda(db),
        const ReminderSettings(),
        now,
      );
      expect(plan, hasLength(maxScheduledReminders));
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
      }
    });

    test('días de anticipación desde el texto guardado', () {
      expect(ReminderSettings.parseDays('3, 1,x,0,3'), [1, 3]);
      expect(ReminderSettings.formatDays([7, 1, 3]), '1,3,7');
      expect(ReminderSettings.parseDays(''), isEmpty);
    });
  });
}
