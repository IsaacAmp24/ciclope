import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ciclope/data/database.dart';
import 'package:ciclope/domain/spaced_repetition.dart';
import 'package:ciclope/domain/study.dart';

import 'agenda_reminders_test.dart' show loadAgenda;

/// Martes 8 de diciembre de 2026, 9:00.
final now = DateTime(2026, 12, 8, 9);

Flashcard card({
  double ease = 2.5,
  int interval = 0,
  int reps = 0,
  int lapses = 0,
  DateTime? due,
}) => Flashcard(
  id: 1,
  front: 'f',
  back: 'b',
  ease: ease,
  intervalDays: interval,
  repetitions: reps,
  lapses: lapses,
  due: due,
  createdAt: now,
);

void main() {
  group('Repaso espaciado', () {
    test('una tarjeta nueva: Bien vuelve mañana, Fácil en 4 días', () {
      final bien = scheduleReview(card(), ReviewRating.bien, now);
      expect(bien.intervalDays, 1);
      expect(bien.due, DateTime(2026, 12, 9));
      expect(bien.repetitions, 1);
      final facil = scheduleReview(card(), ReviewRating.facil, now);
      expect(facil.intervalDays, 4);
      expect(facil.ease, closeTo(2.65, 1e-9));
    });

    test('los aciertos alargan el intervalo según la facilidad', () {
      final second = scheduleReview(
        card(interval: 1, reps: 1),
        ReviewRating.bien,
        now,
      );
      expect(second.intervalDays, 3);
      final third = scheduleReview(
        card(interval: 3, reps: 2),
        ReviewRating.bien,
        now,
      );
      expect(third.intervalDays, 8); // 3 × 2.5 = 7.5 → 8
    });

    test('Otra vez reinicia, baja la facilidad y vuelve en minutos', () {
      final s = scheduleReview(
        card(ease: 2.5, interval: 20, reps: 4),
        ReviewRating.otraVez,
        now,
      );
      expect(s.repetitions, 0);
      expect(s.lapses, 1);
      expect(s.ease, closeTo(2.3, 1e-9));
      expect(s.due, now.add(relearnDelay));
      expect(describeInterval(s, now), '10 min');
    });

    test('la facilidad nunca baja de 1.3', () {
      var c = card(ease: 1.35, interval: 5, reps: 3);
      final s = scheduleReview(c, ReviewRating.dificil, now);
      expect(s.ease, minEase);
      c = card(ease: 1.3, interval: 5, reps: 3);
      expect(scheduleReview(c, ReviewRating.otraVez, now).ease, minEase);
    });

    test(
      'antes de un examen, la tarjeta vuelve a más tardar el día anterior',
      () {
        final s = scheduleReview(
          card(interval: 10, reps: 3),
          ReviewRating.bien,
          now,
          examDay: DateTime(2026, 12, 12, 10),
        );
        expect(s.due, DateTime(2026, 12, 11));
        expect(s.intervalDays, 3);
        // Examen mañana: vuelve mañana (no hoy, ya la repasaste).
        final tomorrow = scheduleReview(
          card(interval: 10, reps: 3),
          ReviewRating.bien,
          now,
          examDay: DateTime(2026, 12, 9, 8),
        );
        expect(tomorrow.due, DateTime(2026, 12, 9));
      },
    );

    test('textos del intervalo', () {
      CardSchedule s(int d) => CardSchedule(
        ease: 2.5,
        intervalDays: d,
        repetitions: 1,
        lapses: 0,
        due: now,
      );
      expect(describeInterval(s(1), now), '1 día');
      expect(describeInterval(s(5), now), '5 días');
      expect(describeInterval(s(21), now), '3 sem');
      expect(describeInterval(s(90), now), '3 meses');
      expect(describeInterval(s(365), now), '1 año');
    });

    test('Difícil < Bien < Fácil en cuanto la tarjeta ya se vio', () {
      for (final c in [
        card(interval: 1, reps: 1),
        card(interval: 2, reps: 2, ease: minEase),
        card(interval: 10, reps: 4),
      ]) {
        int days(ReviewRating r) => scheduleReview(c, r, now).intervalDays;
        expect(days(ReviewRating.dificil), lessThan(days(ReviewRating.bien)));
        expect(days(ReviewRating.bien), lessThan(days(ReviewRating.facil)));
      }
      // Nueva: Difícil la trae en 10 min (en la misma sesión), sin castigo.
      final hard = scheduleReview(card(), ReviewRating.dificil, now);
      expect(describeInterval(hard, now), '10 min');
      expect(hard.ease, 2.5);
      expect(scheduleReview(card(), ReviewRating.bien, now).intervalDays, 1);
    });

    test('isDue: nuevas y vencidas sí, futuras no', () {
      expect(isDue(card(), now), isTrue);
      expect(isDue(card(due: DateTime(2026, 12, 8)), now), isTrue);
      expect(isDue(card(due: DateTime(2026, 12, 9)), now), isFalse);
    });

    test(
      'isDue: las de días tocan desde temprano; las de 10 min, a la hora',
      () {
        final early = DateTime(2026, 12, 8, 3, 50);
        final later = DateTime(2026, 12, 8, 6);
        expect(isDue(card(interval: 3, due: later), early), isTrue);
        expect(isDue(card(interval: 0, reps: 1, due: later), early), isFalse);
        expect(isDue(card(interval: 0, reps: 1, due: later), later), isTrue);
      },
    );
  });

  group('Estadísticas de estudio', () {
    late AppDatabase db;
    late int courseId;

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
        ),
      );
      courseId = await db.saveCourse(
        CoursesCompanion.insert(cycleId: cycleId, name: 'Estadística'),
      );
    });

    tearDown(() => db.close());

    Future<StudyData> load() async => StudyData(
      agenda: await loadAgenda(db),
      topics: await db.watchTopics().first,
      sessions: await db.watchStudySessions().first,
      cards: await db.watchFlashcards().first,
      habits: await db.watchHabits().first,
      checks: await db.watchHabitChecks().first,
    );

    Future<void> studied(DateTime at, int minutes, {int? course}) =>
        db.saveStudySession(
          StudySessionsCompanion.insert(
            courseId: Value(course),
            start: at,
            minutes: minutes,
          ),
        );

    test('minutos de la semana, del día, por curso y la racha', () async {
      await studied(
        DateTime(2026, 12, 6, 20),
        60,
        course: courseId,
      ); // dom pasado
      await studied(DateTime(2026, 12, 7, 18), 25, course: courseId); // lunes
      await studied(DateTime(2026, 12, 7, 19), 25); // lunes, sin curso
      await studied(DateTime(2026, 12, 8, 8), 50, course: courseId); // hoy

      final s = await load();
      expect(s.minutesThisWeek(now), 100);
      expect(s.minutesOn(now), 50);
      expect(s.minutesThisWeek(now, courseId: courseId), 75);
      expect(s.weekDays(now), [50, 50, 0, 0, 0, 0, 0]);
      expect(s.weekByCourse(now), [(courseId, 75), (null, 25)]);
      expect(s.streak(now), 3);
      expect(s.totalMinutes(courseId: courseId), 135);
    });

    test('la racha sigue viva si hoy todavía no estudiaste', () async {
      await studied(DateTime(2026, 12, 6, 20), 30);
      await studied(DateTime(2026, 12, 7, 20), 30);
      expect((await load()).streak(now), 2);
      expect((await load()).streak(DateTime(2026, 12, 9, 9)), 0);
    });

    test('hábitos de la semana', () async {
      final h = await db.saveHabit(
        HabitsCompanion.insert(name: 'Leer', targetPerWeek: const Value(2)),
      );
      await db.setHabitDone(h, DateTime(2026, 12, 7, 22), true);
      await db.setHabitDone(h, now, true);
      await db.setHabitDone(h, now, true); // dos veces el mismo día no suma
      final week = (await load()).habitWeeks(now).single;
      expect(week.days, [true, true, false, false, false, false, false]);
      expect(week.doneToday, isTrue);
      expect(week.reached, isTrue);
      await db.setHabitDone(h, now, false);
      expect((await load()).habitWeeks(now).single.count, 1);
    });

    test('prioridades: examen con temas pendientes y tarjetas', () async {
      await db.saveEvent(
        EventsCompanion.insert(
          title: 'Parcial',
          kind: EventKind.examen,
          courseId: Value(courseId),
          start: DateTime(2026, 12, 11, 10),
        ),
      );
      await db.saveEvent(
        EventsCompanion.insert(
          title: 'Repasar',
          kind: EventKind.estudio,
          courseId: Value(courseId),
          start: DateTime(2026, 12, 10, 10),
        ),
      );
      final t = await db.saveTopic(
        TopicsCompanion.insert(courseId: courseId, title: 'Regresión'),
      );
      await db.saveTopic(
        TopicsCompanion.insert(
          courseId: courseId,
          title: 'Muestreo',
          status: const Value(TopicStatus.dominado),
        ),
      );
      await db.saveFlashcard(
        FlashcardsCompanion.insert(
          courseId: Value(courseId),
          topicId: Value(t),
          front: '¿Qué es r²?',
          back: 'Coeficiente de determinación',
        ),
      );
      await studied(DateTime(2026, 12, 5, 10), 40, course: courseId);

      final s = await load();
      final p = s.priorities(now).single;
      expect(p.event.title, 'Parcial');
      expect(p.daysLeft, 3);
      expect(p.pendingTopics, 1);
      expect(p.totalTopics, 2);
      expect(p.dueCards, 1);
      expect(p.minutesLast7Days, 40);
      expect(s.nextExamOf(courseId, now), DateTime(2026, 12, 11, 10));
    });

    test('el buscador ignora tildes y mayúsculas', () async {
      await db.saveTopic(
        TopicsCompanion.insert(
          courseId: courseId,
          title: 'Distribución normal',
          notes: const Value('Campana de Gauss'),
        ),
      );
      await db.saveFlashcard(
        FlashcardsCompanion.insert(front: 'Media de la normal', back: 'μ'),
      );
      final s = await load();
      expect(s.search('distribucion').topics, hasLength(1));
      expect(s.search('GAUSS').topics, hasLength(1));
      expect(s.search('normal').cards, hasLength(1));
      expect(s.search('  ').topics, isEmpty);
    });

    test('primero las tarjetas vencidas y después las nuevas', () async {
      await db.saveFlashcard(
        FlashcardsCompanion.insert(front: 'nueva', back: '-'),
      );
      await db.saveFlashcard(
        FlashcardsCompanion.insert(
          front: 'vencida',
          back: '-',
          due: Value(DateTime(2026, 12, 7)),
          repetitions: const Value(2),
        ),
      );
      await db.saveFlashcard(
        FlashcardsCompanion.insert(
          front: 'futura',
          back: '-',
          due: Value(DateTime(2026, 12, 20)),
        ),
      );
      final due = (await load()).dueCards(now).map((c) => c.front).toList();
      expect(due, ['vencida', 'nueva']);
    });
  });

  test('fmtMinutes', () {
    expect(fmtMinutes(45), '45 min');
    expect(fmtMinutes(60), '1 h');
    expect(fmtMinutes(80), '1 h 20 min');
  });

  test('withCourse no repite el curso si el título ya lo nombra', () {
    expect(
      withCourse('Examen final de Estadística', 'Estadística inferencial'),
      'Examen final de Estadística',
    );
    expect(
      withCourse('Examen final de Finanzas', 'Finanzas II'),
      'Examen final de Finanzas',
    );
    expect(
      withCourse('Examen de estadistica', 'Estadística inferencial'),
      'Examen de estadistica',
    );
    expect(
      withCourse('Exposición del proyecto', 'Marketing digital'),
      'Exposición del proyecto de Marketing digital',
    );
    // Si el título no nombra el curso, se agrega.
    expect(withCourse('Parcial 1', 'Inglés V'), 'Parcial 1 de Inglés V');
  });
}
