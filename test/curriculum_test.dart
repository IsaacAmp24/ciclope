import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mi_vida_universitaria/data/database.dart';
import 'package:mi_vida_universitaria/data/demo_seed.dart';
import 'package:mi_vida_universitaria/domain/curriculum.dart';
import 'package:mi_vida_universitaria/domain/history.dart';
import 'package:mi_vida_universitaria/ui/courses/history_text.dart';

import 'academic_snapshot_test.dart' show snapshotOf;

Future<Curriculum> curriculumOf(AppDatabase db) async =>
    Curriculum.build(await snapshotOf(db), await db.watchPrerequisites().first);

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Subject named(Curriculum c, String name) =>
      c.subjects.firstWhere((s) => s.name == name);

  group('malla de ejemplo', () {
    late Curriculum c;
    setUp(() async {
      await seedDemoData(db);
      c = await curriculumOf(db);
    });

    test('los dos intentos de Microeconomía son un solo curso', () {
      final micro = named(c, 'Microeconomía');
      expect(micro.attempts, hasLength(2));
      expect(micro.state, SubjectState.aprobado);
      expect(micro.attemptNumber(micro.latest.course.id), 2);
      expect(micro.approvedAttempt, same(micro.latest));
      expect(c.subjects.where((s) => s.name == 'Microeconomía'), hasLength(1));
    });

    test('lo pendiente queda disponible o bloqueado según sus requisitos', () {
      // Planeamiento pide Introducción a la administración (aprobada).
      expect(
        named(c, 'Planeamiento estratégico').state,
        SubjectState.disponible,
      );
      // Finanzas corporativas pide Finanzas II, que está en curso.
      final fc = named(c, 'Finanzas corporativas');
      expect(fc.state, SubjectState.bloqueado);
      expect(fc.missing.single.name, 'Finanzas II');
      expect(named(c, 'Finanzas II').unlocks, contains(fc));
      // Prácticas pide 150 créditos aprobados y hay 80.
      final practicas = named(c, 'Prácticas preprofesionales');
      expect(practicas.state, SubjectState.bloqueado);
      expect(practicas.creditsMissing, 70);
    });

    test('la cadena más larga va de Metodología al Taller de tesis', () {
      final chain = c.longestPendingChain();
      expect(chain.map((s) => s.name), [
        // Empata con Estadística inferencial; gana el primero en la malla.
        anyOf('Metodología de la investigación', 'Estadística inferencial'),
        'Seminario de tesis I',
        'Seminario de tesis II',
        'Taller de tesis',
      ]);
      expect(chain.first.state, SubjectState.enCurso);
    });

    test('no deja armar un círculo de requisitos', () {
      final sem1 = named(c, 'Seminario de tesis I');
      final taller = named(c, 'Taller de tesis');
      expect(c.canRequire(taller, sem1), isTrue);
      expect(c.canRequire(sem1, taller), isFalse);
      expect(c.canRequire(sem1, sem1), isFalse);
      expect(c.allUnlocks(sem1).map((s) => s.name), {
        'Seminario de tesis II',
        'Taller de tesis',
      });
    });

    test('el historial suma lo mismo que la carrera', () {
      final h = AcademicHistory.build(c.snapshot, c);
      // 5 ciclos cerrados y el actual.
      expect(h.records, hasLength(6));
      expect(h.records.last.isCurrent, isTrue);
      expect(h.records[1].failed, 1);
      expect(h.records[1].creditsApproved, 13);
      expect(h.failedCourses, 1);
      expect(h.retaken.single.name, 'Microeconomía');
      // El acumulado del último ciclo cerrado es el de la carrera.
      expect(h.records[4].cumulative, closeTo(c.snapshot.careerAverage!, 1e-9));
      expect(h.bestCycle, isNotNull);
      expect(h.lastCumulativeChange, isNotNull);
    });

    test('el historial en texto, para compartir', () async {
      await initializeDateFormatting('es');
      final text = historyText(AcademicHistory.build(c.snapshot, c));
      expect(text, startsWith('Historial académico de María\n'));
      expect(
        text,
        contains('- Microeconomía (4 cr): 9.0, desaprobado (1.ª vez)'),
      );
      expect(
        text,
        contains('- Microeconomía (4 cr): 12.0, aprobado (2.ª vez)'),
      );
      expect(text, contains('Ciclo 6 (en curso)'));
      expect(text, contains('parcial, en curso'));
      // Los ciclos por venir no son historial.
      expect(text, isNot(contains('Ciclo 7')));
    });
  });

  test('planear un curso antes que su requisito se marca', () async {
    await seedDemoData(db);
    var c = await curriculumOf(db);
    final sem2 = named(c, 'Seminario de tesis II');
    final sem1 = named(c, 'Seminario de tesis I');
    expect(sem2.isMisplaced, isFalse);
    // Se mueve Seminario II al mismo ciclo que Seminario I.
    await db.saveCourse(
      CoursesCompanion(
        id: Value(sem2.course.id),
        cycleId: Value(sem1.course.cycleId),
      ),
    );
    c = await curriculumOf(db);
    expect(named(c, 'Seminario de tesis II').isMisplaced, isTrue);
  });

  test('volver a llevar copia la fórmula y hereda los requisitos', () async {
    await seedDemoData(db);
    var c = await curriculumOf(db);
    final est = named(c, 'Estadística inferencial');
    final comps = est.latest.components.length;
    expect(comps, greaterThan(0));
    // Se desaprueba y se vuelve a llevar en el ciclo 7.
    await db.saveCourse(
      CoursesCompanion(
        id: Value(est.course.id),
        status: const Value(CourseStatus.desaprobado),
      ),
    );
    c = await curriculumOf(db);
    expect(named(c, 'Estadística inferencial').state, SubjectState.porRepetir);
    final c7 = c.snapshot.cycles.firstWhere((cy) => cy.cycle.number == 7);
    final id = await db.retakeCourse(
      est.course,
      c7.cycle.id,
      CourseStatus.pendiente,
    );

    c = await curriculumOf(db);
    final again = named(c, 'Estadística inferencial');
    expect(again.attempts, hasLength(2));
    expect(again.latest.course.id, id);
    expect(again.latest.components, hasLength(comps));
    expect(again.latest.grades.currentAverage, isNull);
    expect(again.requires.single.name, 'Estadística descriptiva');
    expect(again.state, SubjectState.disponible);
    expect(
      named(c, 'Seminario de tesis I').missing.map((s) => s.name),
      contains('Estadística inferencial'),
    );

    // Si se borra el primer intento, el segundo se queda con todo.
    await db.deleteCourse(est.course.id);
    c = await curriculumOf(db);
    final left = named(c, 'Estadística inferencial');
    expect(left.id, id);
    expect(left.attempts, hasLength(1));
    expect(left.requires.single.name, 'Estadística descriptiva');
    expect(
      named(c, 'Seminario de tesis I').requires.map((s) => s.name),
      contains('Estadística inferencial'),
    );
  });

  test('vincular un intento anterior junta los requisitos', () async {
    await seedDemoData(db);
    var c = await curriculumOf(db);
    final cycles = c.snapshot.cycles;
    // Un curso suelto con el mismo nombre que uno desaprobado antes.
    final first = await db.saveCourse(
      CoursesCompanion.insert(
        cycleId: cycles[0].cycle.id,
        name: 'Filosofía',
        status: const Value(CourseStatus.desaprobado),
      ),
    );
    final second = await db.saveCourse(
      CoursesCompanion.insert(
        cycleId: cycles[6].cycle.id,
        name: 'filosofía ',
        status: const Value(CourseStatus.pendiente),
      ),
    );
    final logic = await db.saveCourse(
      CoursesCompanion.insert(cycleId: cycles[8].cycle.id, name: 'Lógica'),
    );
    await db.setPrerequisites(second, {named(c, 'Ética').id});
    await db.setPrerequisites(logic, {second});

    c = await curriculumOf(db);
    expect(c.retakeCandidates(second).single.id, first);
    await db.linkRetake(second, first);

    c = await curriculumOf(db);
    final filo = c.subjectOf(second)!;
    expect(filo.id, first);
    expect(filo.attempts, hasLength(2));
    expect(filo.requires.single.name, 'Ética');
    expect(c.subjectOf(logic)!.requires.single, same(filo));
    expect(c.retakeCandidates(second), isEmpty);
  });
}
