import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ciclope/data/database.dart';

import 'generated_migrations/schema.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  for (final from in [1, 2, 3, 4]) {
    test('la migración $from → 5 deja el esquema esperado', () async {
      final schema = await verifier.schemaAt(from);
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 5);
      await db.close();
    });
  }

  test('las notas de la fase 1 sobreviven a la migración', () async {
    final schema = await verifier.schemaAt(1);
    // Datos con el esquema 1, escritos directamente en SQL.
    for (final sql in [
      "INSERT INTO careers (id, student_name, career_name) VALUES (1, 'Ana', 'Derecho')",
      "INSERT INTO cycles (id, career_id, number, name, is_current) VALUES (1, 1, 3, 'Ciclo 3', 1)",
      "INSERT INTO courses (id, cycle_id, name, credits) VALUES (1, 1, 'Derecho civil', 4)",
      "INSERT INTO grade_components (id, course_id, name, weight, count) VALUES (1, 1, 'Parcial', 40, 1)",
      'INSERT INTO grades (component_id, slot, score) VALUES (1, 0, 15.5)',
    ]) {
      schema.rawDatabase.execute(sql);
    }

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 5);

    final career = await db.watchCareer().first;
    expect(career!.studentName, 'Ana');
    expect(career.classReminderMinutes, 30);
    expect(career.eventReminderDays, '1,3');
    expect(career.notificationsEnabled, isFalse);
    expect(career.theme, 'bosque');
    final grades = await db.watchAllGrades().first;
    expect(grades.single.score, 15.5);
    final courses = await db.watchAllCourses().first;
    expect(courses.single.status, CourseStatus.enCurso);

    // Las tablas nuevas se pueden usar.
    await db.saveSession(
      ClassSessionsCompanion.insert(
        courseId: 1,
        weekday: 2,
        startMinute: 8 * 60,
        endMinute: 10 * 60,
      ),
    );
    expect(await db.watchSessions().first, hasLength(1));
    await db.close();
  });

  test('la agenda de la fase 2 sobrevive y el estudio queda listo', () async {
    final schema = await verifier.schemaAt(2);
    for (final sql in [
      "INSERT INTO careers (id, student_name, career_name, notifications_enabled, class_reminder_minutes) VALUES (1, 'Ana', 'Derecho', 1, 15)",
      "INSERT INTO cycles (id, career_id, number, name, is_current) VALUES (1, 1, 3, 'Ciclo 3', 1)",
      "INSERT INTO courses (id, cycle_id, name) VALUES (1, 1, 'Derecho civil')",
      "INSERT INTO class_sessions (course_id, weekday, start_minute, end_minute) VALUES (1, 2, 480, 600)",
      "INSERT INTO tasks (title, course_id) VALUES ('Leer el código', 1)",
    ]) {
      schema.rawDatabase.execute(sql);
    }

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 5);

    final career = await db.watchCareer().first;
    expect(career!.notificationsEnabled, isTrue);
    expect(career.classReminderMinutes, 15);
    expect(career.weeklyStudyGoalMinutes, 300);
    expect(career.pomodoroMinutes, 25);
    expect(await db.watchSessions().first, hasLength(1));
    expect(await db.watchTasks().first, hasLength(1));

    final topic = await db.saveTopic(
      TopicsCompanion.insert(courseId: 1, title: 'Contratos'),
    );
    await db.saveFlashcard(
      FlashcardsCompanion.insert(
        courseId: const Value(1),
        topicId: Value(topic),
        front: '¿Qué es un contrato?',
        back: 'Un acuerdo que crea obligaciones.',
      ),
    );
    await db.saveStudySession(
      StudySessionsCompanion.insert(
        courseId: const Value(1),
        start: DateTime(2026, 12, 8, 9),
        minutes: 25,
      ),
    );
    expect(await db.watchFlashcards().first, hasLength(1));
    expect((await db.watchStudySessions().first).single.minutes, 25);
    await db.close();
  });

  test('los cursos de la fase 4 sobreviven y la malla queda lista', () async {
    final schema = await verifier.schemaAt(3);
    for (final sql in [
      "INSERT INTO careers (id, student_name, career_name) VALUES (1, 'Ana', 'Derecho')",
      "INSERT INTO cycles (id, career_id, number, name, is_closed) VALUES (1, 1, 1, 'Ciclo 1', 1)",
      "INSERT INTO cycles (id, career_id, number, name, is_current) VALUES (2, 1, 2, 'Ciclo 2', 1)",
      "INSERT INTO courses (id, cycle_id, name, status, manual_final_grade) VALUES (1, 1, 'Derecho romano', 'desaprobado', 9)",
      "INSERT INTO courses (id, cycle_id, name) VALUES (2, 2, 'Derecho romano')",
      "INSERT INTO courses (id, cycle_id, name, status) VALUES (3, 2, 'Derecho civil', 'pendiente')",
      "INSERT INTO topics (course_id, title) VALUES (2, 'Personas')",
    ]) {
      schema.rawDatabase.execute(sql);
    }

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 5);

    final courses = await db.watchAllCourses().first;
    expect(courses, hasLength(3));
    expect(
      courses.every((c) => c.retakeOfId == null && c.minCredits == 0),
      isTrue,
    );
    expect(await db.watchTopics().first, hasLength(1));

    await db.linkRetake(2, 1);
    await db.setPrerequisites(3, {1}, minCredits: 20);
    final after = {for (final c in await db.watchAllCourses().first) c.id: c};
    expect(after[2]!.retakeOfId, 1);
    expect(after[3]!.minCredits, 20);
    expect((await db.watchPrerequisites().first).single.requiresId, 1);
    await db.close();
  });
}
