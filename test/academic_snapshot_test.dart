import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_vida_universitaria/data/database.dart';
import 'package:mi_vida_universitaria/data/demo_seed.dart';
import 'package:mi_vida_universitaria/domain/academic_snapshot.dart';
import 'package:mi_vida_universitaria/domain/grade_calculator.dart';

Future<AcademicSnapshot> snapshotOf(AppDatabase db) async =>
    AcademicSnapshot.build(
      career: await db.watchCareer().first,
      cycles: await db.watchCycles().first,
      courses: await db.watchAllCourses().first,
      components: await db.watchAllComponents().first,
      grades: await db.watchAllGrades().first,
    );

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('los datos de ejemplo cargan una carrera de 10 ciclos', () async {
    await seedDemoData(db);
    final s = await snapshotOf(db);
    expect(s.career!.studentName, 'María');
    expect(s.cycles, hasLength(10));
    expect(s.currentCycle!.cycle.number, 6);
    expect(s.closedCycles, 5);
    // 5 ciclos cerrados: 16 + 13 + 20 + 16 + 15 créditos (Microeconomía se desaprobó en el 2 y se aprobó en el 3).
    expect(s.approvedCredits, 80);
    expect(s.careerAverage, isNotNull);
  });

  test('Estadística aparece en riesgo y primero en la lista', () async {
    await seedDemoData(db);
    final s = await snapshotOf(db);
    final attention = s.coursesNeedingAttention;
    expect(attention, isNotEmpty);
    expect(attention.first.course.name, 'Estadística inferencial');
    expect(attention.first.risk, isIn([Risk.high, Risk.lost]));
  });

  test('guardar, cambiar y quitar una nota', () async {
    await seedDemoData(db);
    var s = await snapshotOf(db);
    final marketing = s.currentCycle!.courses.firstWhere(
      (c) => c.course.name == 'Marketing digital',
    );
    final proyecto = marketing.components.first.component;
    expect(marketing.grades.currentAverage, isNull);

    await db.setGrade(proyecto.id, 0, 15);
    await db.setGrade(proyecto.id, 0, 17);
    s = await snapshotOf(db);
    var view = s.courseById(marketing.course.id)!;
    expect(view.grades.currentAverage, 17);
    expect(view.grades.evaluatedWeight, 50);

    await db.setGrade(proyecto.id, 0, null);
    s = await snapshotOf(db);
    view = s.courseById(marketing.course.id)!;
    expect(view.grades.currentAverage, isNull);
  });

  test('reducir la cantidad de notas borra las que sobran', () async {
    await seedDemoData(db);
    final s = await snapshotOf(db);
    final pc = s.currentCycle!.courses
        .firstWhere((c) => c.course.name == 'Metodología de la investigación')
        .components
        .first
        .component;
    await db.saveComponent(
      GradeComponentsCompanion(
        id: Value(pc.id),
        count: const Value(2),
        dropLowest: const Value(0),
      ),
    );
    final grades = (await db.watchAllGrades().first).where(
      (g) => g.componentId == pc.id,
    );
    expect(grades.map((g) => g.slot), unorderedEquals([0, 1]));
  });

  test('borrar un curso borra sus evaluaciones y notas', () async {
    await seedDemoData(db);
    final s = await snapshotOf(db);
    final course = s.currentCycle!.courses.first;
    await db.deleteCourse(course.course.id);
    final components = await db.watchAllComponents().first;
    expect(components.where((c) => c.courseId == course.course.id), isEmpty);
    final compIds = course.components.map((c) => c.component.id).toSet();
    final grades = await db.watchAllGrades().first;
    expect(grades.where((g) => compIds.contains(g.componentId)), isEmpty);
  });

  test('regla de aprobación configurable', () async {
    await seedDemoData(db);
    final career = await db.watchCareer().first;
    await db.saveCareer(
      CareersCompanion(
        id: Value(career!.id),
        passingGrade: const Value(13),
        roundFinal: const Value(false),
      ),
    );
    final s = await snapshotOf(db);
    expect(s.rules.passingThreshold, 13);
    expect(s.rules.passes(12.9), isFalse);
    expect(const GradeRules().passes(10.5), isTrue);
  });
}
