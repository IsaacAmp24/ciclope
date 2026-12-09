import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ciclope/data/backup.dart';
import 'package:ciclope/data/database.dart';
import 'package:ciclope/data/demo_seed.dart';

/// Todas las filas de todas las tablas, para comparar dos bases.
Future<Map<String, List<Map<String, Object?>>>> dump(AppDatabase db) async => {
  for (final t in db.allTables)
    t.actualTableName: [
      for (final r
          in await db
              .customSelect('SELECT * FROM "${t.actualTableName}" ORDER BY id')
              .get())
        r.data,
    ],
};

void main() {
  late AppDatabase source;
  late AppDatabase target;

  // Dos bases en memoria a la vez es justo lo que queremos aquí.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    source = AppDatabase(NativeDatabase.memory());
    target = AppDatabase(NativeDatabase.memory());
    await seedDemoData(source);
  });

  tearDown(() async {
    await source.close();
    await target.close();
  });

  test('exportar y restaurar deja exactamente los mismos datos', () async {
    final json = await Backup.export(source);
    // La base de destino tiene otra cosa que debe desaparecer.
    await target.saveCareer(
      CareersCompanion.insert(studentName: 'Otro', careerName: 'Otra'),
    );

    final contents = Backup.parse(target, json);
    expect(contents.count('courses'), greaterThan(0));
    expect(contents.count('tasks'), greaterThan(0));
    await Backup.restore(target, contents);

    expect(await dump(target), await dump(source));
    // Las relaciones siguen sanas.
    final fk = await target.customSelect('PRAGMA foreign_key_check').get();
    expect(fk, isEmpty);
  });

  test('restaurar avisa a la app (los streams se actualizan)', () async {
    final json = await Backup.export(source);
    final careers = target.watchCareer();
    expect(await careers.first, isNull);
    await Backup.restore(target, Backup.parse(target, json));
    expect(await careers.first, isNotNull);
  });

  test('una copia de cuando la app se llamaba Mi vida U se restaura', () async {
    final json = (await Backup.export(source))
        .replaceFirst('"app": "ciclope"', '"app": "mi_vida_universitaria"');
    expect(json, contains('"app": "mi_vida_universitaria"'));
    await Backup.restore(target, Backup.parse(target, json));
    expect(await dump(target), await dump(source));
  });

  test('un archivo cualquiera se rechaza sin tocar la base', () async {
    for (final bad in [
      'hola',
      '[]',
      '{"app":"otra"}',
      jsonEncode({
        'app': Backup.appId,
        'formatVersion': 1,
        'schemaVersion': 2,
        'tables': {'inventada': []},
      }),
      jsonEncode({
        'app': Backup.appId,
        'formatVersion': 1,
        'schemaVersion': 2,
        'tables': {
          'courses': [
            {'id': 1, 'columna_rara': 3},
          ],
        },
      }),
    ]) {
      expect(
        () => Backup.parse(source, bad),
        throwsA(isA<BackupException>()),
        reason: bad,
      );
    }
    expect((await dump(source))['courses'], isNotEmpty);
  });

  test('una copia de una versión más nueva se rechaza', () {
    final json = jsonEncode({
      'app': Backup.appId,
      'formatVersion': 1,
      'schemaVersion': 99,
      'tables': <String, Object>{},
    });
    expect(
      () => Backup.parse(source, json),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains('más nueva'),
        ),
      ),
    );
  });

  test('una copia de la versión 1 (sin agenda) se restaura', () async {
    final full =
        jsonDecode(await Backup.export(source)) as Map<String, Object?>;
    final tables = Map<String, Object?>.of(
      full['tables']! as Map<String, Object?>,
    );
    for (final t in [
      'class_sessions',
      'session_cancellations',
      'events',
      'tasks',
    ]) {
      tables.remove(t);
    }
    // En la v1 la carrera no tenía los ajustes de avisos.
    final careers = [
      for (final c in tables['careers']! as List)
        Map<String, Object?>.of(c as Map<String, Object?>)..removeWhere(
          (k, _) =>
              k.contains('reminder') ||
              k.contains('notification') ||
              k.contains('daily'),
        ),
    ];
    tables['careers'] = careers;
    final v1 = jsonEncode({...full, 'schemaVersion': 1, 'tables': tables});

    await Backup.restore(target, Backup.parse(target, v1));
    final career = await target.watchCareer().first;
    expect(career, isNotNull);
    expect(career!.notificationsEnabled, isFalse);
    expect(await target.watchTasks().first, isEmpty);
    expect((await dump(target))['courses'], (await dump(source))['courses']);
  });

  test('un curso que apunta a uno posterior se restaura', () async {
    final career = await source
        .into(source.careers)
        .insert(
          CareersCompanion.insert(studentName: 'Ana', careerName: 'Derecho'),
        );
    final cycle = await source.saveCycle(
      CyclesCompanion.insert(careerId: career, number: 1, name: 'Ciclo 1'),
    );
    final early = await source.saveCourse(
      CoursesCompanion.insert(cycleId: cycle, name: 'Romano'),
    );
    final later = await source.saveCourse(
      CoursesCompanion.insert(cycleId: cycle, name: 'Romano (1.ª vez)'),
    );
    // El de id menor es el segundo intento del de id mayor.
    await source.linkRetake(early, later);
    await source.setPrerequisites(later, {early});

    final json = await Backup.export(source);
    await Backup.restore(target, Backup.parse(target, json));
    expect(await dump(target), await dump(source));
  });

  test('nombre de archivo con la fecha', () {
    expect(Backup.fileName(DateTime(2026, 12, 8)), 'ciclope-2026-12-08.json');
  });
}
