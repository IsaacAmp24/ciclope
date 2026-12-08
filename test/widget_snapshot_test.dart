import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mi_vida_universitaria/data/database.dart';
import 'package:mi_vida_universitaria/data/demo_seed.dart';
import 'package:mi_vida_universitaria/domain/agenda.dart';
import 'package:mi_vida_universitaria/domain/widget_snapshot.dart';

import 'agenda_reminders_test.dart' show loadAgenda;

void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting('es'));
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('sin carrera el widget pide abrir la app', () {
    final s = buildWidgetSnapshot(null, DateTime(2026, 12, 8, 9));
    expect(s['ready'], isFalse);
  });

  test('con los datos de ejemplo trae clases, evaluaciones y tareas', () async {
    await seedDemoData(db);
    final now = DateTime.now();
    final s = buildWidgetSnapshot(await loadAgenda(db), now);
    expect(s['ready'], isTrue);

    final classes = (s['classes']! as List).cast<Map<String, Object?>>();
    expect(classes, isNotEmpty);
    // En orden, ninguna terminada y todas dentro de los próximos 8 días.
    final limit = dateOnly(now).add(const Duration(days: 8));
    int? previous;
    for (final c in classes) {
      final start = c['start']! as int;
      final end = c['end']! as int;
      expect(end, greaterThan(now.millisecondsSinceEpoch));
      expect(start, lessThan(limit.millisecondsSinceEpoch));
      expect(end, greaterThan(start));
      if (previous != null) expect(start, greaterThanOrEqualTo(previous));
      previous = start;
      expect(c['title'], isNotEmpty);
    }

    final evals = (s['evals']! as List).cast<Map<String, Object?>>();
    expect(evals.length, lessThanOrEqualTo(5));
    for (final e in evals) {
      expect(e['course'], isNotEmpty);
    }

    final tasks = (s['tasks']! as List).cast<Map<String, Object?>>();
    expect(tasks, isNotEmpty);
    final dues = tasks.map((t) => t['due']! as int).toList();
    expect(dues, [...dues]..sort());
  });
}
