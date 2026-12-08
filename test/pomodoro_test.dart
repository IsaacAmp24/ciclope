import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_vida_universitaria/data/database.dart';
import 'package:mi_vida_universitaria/data/pomodoro.dart';
import 'package:mi_vida_universitaria/providers.dart';

class MemoryStore implements PomodoroStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? json) async => value = json;
}

class FakeAlerts implements PomodoroAlerts {
  final scheduled = <(DateTime, String)>[];
  int cancels = 0;
  @override
  Future<void> schedule(DateTime at, String title, String body) async =>
      scheduled.add((at, title));
  @override
  Future<void> cancel() async => cancels++;
}

void main() {
  late AppDatabase db;
  late MemoryStore store;
  late FakeAlerts alerts;
  late DateTime now;

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        pomodoroStoreProvider.overrideWithValue(store),
        pomodoroAlertsProvider.overrideWithValue(alerts),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = MemoryStore();
    alerts = FakeAlerts();
    now = DateTime(2026, 12, 8, 9);
  });
  tearDown(() => db.close());

  test('un pomodoro completo se guarda y empieza el descanso', () async {
    final c = container();
    final p = c.read(pomodoroProvider.notifier);
    await p.ready();
    await p.start(courseId: null, focusMinutes: 25, restMinutes: 5);
    expect(alerts.scheduled.last.$1, DateTime(2026, 12, 8, 9, 25));
    expect(store.value, isNotNull);

    now = DateTime(2026, 12, 8, 9, 25, 1);
    await p.tick();
    final s = c.read(pomodoroProvider);
    expect(s.phase, PomodoroPhase.rest);
    expect(s.endsAt, DateTime(2026, 12, 8, 9, 30));
    expect(s.lastSavedMinutes, 25);
    final saved = (await db.watchStudySessions().first).single;
    expect(saved.minutes, 25);
    expect(saved.isPomodoro, isTrue);
    expect(saved.start, DateTime(2026, 12, 8, 9));

    now = DateTime(2026, 12, 8, 9, 30);
    await p.tick();
    expect(c.read(pomodoroProvider).phase, PomodoroPhase.idle);
    expect(store.value, isNull);
  });

  test('la pausa no cuenta y al parar se guarda lo hecho', () async {
    final c = container();
    final p = c.read(pomodoroProvider.notifier);
    await p.ready();
    await p.start(focusMinutes: 25, restMinutes: 5);
    now = now.add(const Duration(minutes: 10));
    await p.pause();
    expect(alerts.cancels, greaterThan(0));
    now = now.add(const Duration(hours: 2)); // en pausa, no avanza
    expect(c.read(pomodoroProvider).remaining(now).inMinutes, 15);
    await p.resume();
    expect(
      c.read(pomodoroProvider).endsAt,
      now.add(const Duration(minutes: 15)),
    );
    now = now.add(const Duration(minutes: 2));
    expect(await p.stop(), 12);
    expect((await db.watchStudySessions().first).single.minutes, 12);
    expect(c.read(pomodoroProvider).running, isFalse);
  });

  test(
    'con la app cerrada: al volver se guarda y se salta el descanso vencido',
    () async {
      store.value = jsonEncode(
        PomodoroState(
          phase: PomodoroPhase.focus,
          focusMinutes: 25,
          restMinutes: 5,
          phaseStartedAt: now,
          endsAt: now.add(const Duration(minutes: 25)),
        ).toJson(),
      );
      now = DateTime(2026, 12, 8, 11); // dos horas después
      final c = container();
      final p = c.read(pomodoroProvider.notifier);
      await p.ready();
      expect(c.read(pomodoroProvider).phase, PomodoroPhase.idle);
      expect((await db.watchStudySessions().first).single.minutes, 25);
    },
  );

  test('cada cuatro pomodoros el descanso es largo', () async {
    final c = container();
    final p = c.read(pomodoroProvider.notifier);
    await p.ready();
    await p.start(focusMinutes: 25, restMinutes: 5);
    for (var i = 1; i <= 4; i++) {
      now = c.read(pomodoroProvider).endsAt!;
      await p.tick();
      final s = c.read(pomodoroProvider);
      expect(s.phase, PomodoroPhase.rest);
      expect(
        s.endsAt!.difference(now).inMinutes,
        i == 4 ? longRestMinutes : 5,
        reason: 'pomodoro $i',
      );
      await p.skipRest();
    }
    expect(await db.watchStudySessions().first, hasLength(4));
  });

  test('un archivo dañado no rompe nada', () async {
    store.value = '{no es json';
    final c = container();
    final p = c.read(pomodoroProvider.notifier);
    await p.ready();
    expect(c.read(pomodoroProvider).running, isFalse);
  });
}
