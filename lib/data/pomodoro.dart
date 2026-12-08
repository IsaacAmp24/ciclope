import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../providers.dart';
import 'database.dart';
import 'notification_service.dart';

enum PomodoroPhase { idle, focus, rest }

/// Cada cuántos pomodoros toca un descanso largo.
const longRestEvery = 4;
const longRestMinutes = 15;

class PomodoroState {
  const PomodoroState({
    this.phase = PomodoroPhase.idle,
    this.courseId,
    this.topicId,
    this.focusMinutes = 25,
    this.restMinutes = 5,
    this.phaseStartedAt,
    this.endsAt,
    this.pausedLeft,
    this.completedInRow = 0,
    this.lastSavedMinutes,
  });

  final PomodoroPhase phase;
  final int? courseId;
  final int? topicId;
  final int focusMinutes;
  final int restMinutes;

  /// Cuándo empezó la fase actual (para guardar el rato de estudio).
  final DateTime? phaseStartedAt;
  final DateTime? endsAt;

  /// Si está en pausa, cuánto faltaba al pausar.
  final Duration? pausedLeft;

  /// Pomodoros completos seguidos (para el descanso largo).
  final int completedInRow;

  /// Minutos del último pomodoro guardado, para avisarlo en la pantalla.
  final int? lastSavedMinutes;

  bool get running => phase != PomodoroPhase.idle;
  bool get paused => pausedLeft != null;

  Duration get phaseLength => Duration(
    minutes: phase == PomodoroPhase.rest ? currentRestMinutes : focusMinutes,
  );

  int get currentRestMinutes =>
      completedInRow > 0 && completedInRow % longRestEvery == 0
      ? longRestMinutes
      : restMinutes;

  Duration remaining(DateTime now) {
    if (pausedLeft != null) return pausedLeft!;
    if (endsAt == null) return Duration.zero;
    final left = endsAt!.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// Cuánto lleva de la fase actual, sin contar las pausas.
  Duration elapsed(DateTime now) => phaseLength - remaining(now);

  PomodoroState copyWith({
    PomodoroPhase? phase,
    Value<int?>? courseId,
    Value<int?>? topicId,
    int? focusMinutes,
    int? restMinutes,
    Value<DateTime?>? phaseStartedAt,
    Value<DateTime?>? endsAt,
    Value<Duration?>? pausedLeft,
    int? completedInRow,
    Value<int?>? lastSavedMinutes,
  }) => PomodoroState(
    phase: phase ?? this.phase,
    courseId: courseId == null ? this.courseId : courseId.value,
    topicId: topicId == null ? this.topicId : topicId.value,
    focusMinutes: focusMinutes ?? this.focusMinutes,
    restMinutes: restMinutes ?? this.restMinutes,
    phaseStartedAt: phaseStartedAt == null
        ? this.phaseStartedAt
        : phaseStartedAt.value,
    endsAt: endsAt == null ? this.endsAt : endsAt.value,
    pausedLeft: pausedLeft == null ? this.pausedLeft : pausedLeft.value,
    completedInRow: completedInRow ?? this.completedInRow,
    lastSavedMinutes: lastSavedMinutes == null
        ? this.lastSavedMinutes
        : lastSavedMinutes.value,
  );

  Map<String, Object?> toJson() => {
    'phase': phase.name,
    'courseId': courseId,
    'topicId': topicId,
    'focusMinutes': focusMinutes,
    'restMinutes': restMinutes,
    'phaseStartedAt': phaseStartedAt?.millisecondsSinceEpoch,
    'endsAt': endsAt?.millisecondsSinceEpoch,
    'pausedLeftMs': pausedLeft?.inMilliseconds,
    'completedInRow': completedInRow,
  };

  static PomodoroState fromJson(Map<String, Object?> j) {
    DateTime? date(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;
    return PomodoroState(
      phase: PomodoroPhase.values.firstWhere(
        (p) => p.name == j['phase'],
        orElse: () => PomodoroPhase.idle,
      ),
      courseId: j['courseId'] as int?,
      topicId: j['topicId'] as int?,
      focusMinutes: j['focusMinutes'] as int? ?? 25,
      restMinutes: j['restMinutes'] as int? ?? 5,
      phaseStartedAt: date(j['phaseStartedAt']),
      endsAt: date(j['endsAt']),
      pausedLeft: j['pausedLeftMs'] is int
          ? Duration(milliseconds: j['pausedLeftMs']! as int)
          : null,
      completedInRow: j['completedInRow'] as int? ?? 0,
    );
  }
}

/// Dónde se guarda el pomodoro en curso, para retomarlo si se cierra la app.
abstract class PomodoroStore {
  Future<String?> read();
  Future<void> write(String? json);
}

class FilePomodoroStore implements PomodoroStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/pomodoro.json');

  @override
  Future<String?> read() async {
    final f = await _file();
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> write(String? json) async {
    final f = await _file();
    if (json == null) {
      if (await f.exists()) await f.delete();
    } else {
      await f.parent.create(recursive: true);
      await f.writeAsString(json);
    }
  }
}

/// El aviso de fin de pomodoro o de descanso.
abstract class PomodoroAlerts {
  Future<void> schedule(DateTime at, String title, String body);
  Future<void> cancel();
}

class _NotificationAlerts implements PomodoroAlerts {
  @override
  Future<void> schedule(DateTime at, String title, String body) =>
      NotificationService.instance.schedulePomodoro(at, title, body);

  @override
  Future<void> cancel() => NotificationService.instance.cancelPomodoro();
}

final pomodoroStoreProvider = Provider<PomodoroStore>(
  (_) => FilePomodoroStore(),
);
final pomodoroAlertsProvider = Provider<PomodoroAlerts>(
  (_) => _NotificationAlerts(),
);
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final pomodoroProvider = NotifierProvider<PomodoroController, PomodoroState>(
  PomodoroController.new,
);

/// El pomodoro: concentración, descanso, y vuelta a empezar. Cada pomodoro
/// completo se guarda como un rato de estudio del curso elegido.
class PomodoroController extends Notifier<PomodoroState> {
  Timer? _ticker;
  Future<void>? _restoring;

  DateTime get _now => ref.read(clockProvider)();

  @override
  PomodoroState build() {
    ref.onDispose(() => _ticker?.cancel());
    _restoring = _restore();
    return const PomodoroState();
  }

  /// Espera a que termine de leer el pomodoro guardado (para las pruebas).
  Future<void> ready() => _restoring ?? Future.value();

  Future<void> _restore() async {
    try {
      final raw = await ref.read(pomodoroStoreProvider).read();
      if (raw == null) return;
      state = PomodoroState.fromJson(jsonDecode(raw) as Map<String, Object?>);
      // Si la fase terminó con la app cerrada, se pone al día.
      await tick();
      _startTicker();
    } catch (_) {
      // Un archivo dañado no debe impedir abrir la app.
      state = const PomodoroState();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    if (!state.running || state.paused) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _persist() => ref
      .read(pomodoroStoreProvider)
      .write(state.running ? jsonEncode(state.toJson()) : null);

  String _courseName(int? id) {
    final s = ref.read(snapshotProvider).value;
    if (s == null || id == null) return '';
    for (final c in s.allCourses) {
      if (c.course.id == id) return c.course.name;
    }
    return '';
  }

  Future<void> _scheduleAlert() async {
    final alerts = ref.read(pomodoroAlertsProvider);
    if (!state.running || state.paused || state.endsAt == null) {
      await alerts.cancel();
      return;
    }
    final course = _courseName(state.courseId);
    if (state.phase == PomodoroPhase.focus) {
      final rest = (state.completedInRow + 1) % longRestEvery == 0
          ? longRestMinutes
          : state.restMinutes;
      await alerts.schedule(
        state.endsAt!,
        '¡Pomodoro terminado!',
        '${state.focusMinutes} min${course.isEmpty ? '' : ' de $course'}. '
            'Toma $rest min de descanso.',
      );
    } else {
      await alerts.schedule(
        state.endsAt!,
        'Se acabó el descanso',
        'Cuando quieras, empieza otro pomodoro.',
      );
    }
  }

  Future<void> start({
    int? courseId,
    int? topicId,
    required int focusMinutes,
    required int restMinutes,
  }) async {
    final now = _now;
    state = PomodoroState(
      phase: PomodoroPhase.focus,
      courseId: courseId,
      topicId: topicId,
      focusMinutes: focusMinutes,
      restMinutes: restMinutes,
      phaseStartedAt: now,
      endsAt: now.add(Duration(minutes: focusMinutes)),
      // Si se encadena con el anterior, sigue la cuenta del descanso largo.
      completedInRow: state.courseId == courseId ? state.completedInRow : 0,
    );
    await _afterChange();
  }

  Future<void> pause() async {
    if (!state.running || state.paused) return;
    state = state.copyWith(
      pausedLeft: Value(state.remaining(_now)),
      endsAt: const Value(null),
    );
    await _afterChange();
  }

  Future<void> resume() async {
    if (!state.paused) return;
    state = state.copyWith(
      endsAt: Value(_now.add(state.pausedLeft!)),
      pausedLeft: const Value(null),
    );
    await _afterChange();
  }

  /// Termina antes de tiempo. Si [save] y lleva al menos un minuto de
  /// concentración, guarda lo estudiado.
  Future<int> stop({bool save = true}) async {
    var saved = 0;
    if (save && state.phase == PomodoroPhase.focus) {
      final minutes = state.elapsed(_now).inMinutes;
      if (minutes >= 1) {
        await _saveSession(minutes);
        saved = minutes;
      }
    }
    state = PomodoroState(
      courseId: state.courseId,
      topicId: state.topicId,
      focusMinutes: state.focusMinutes,
      restMinutes: state.restMinutes,
      lastSavedMinutes: saved > 0 ? saved : null,
    );
    await _afterChange();
    return saved;
  }

  /// Salta el descanso y empieza otro pomodoro.
  Future<void> skipRest() async {
    if (state.phase != PomodoroPhase.rest) return;
    final now = _now;
    state = state.copyWith(
      phase: PomodoroPhase.focus,
      phaseStartedAt: Value(now),
      endsAt: Value(now.add(Duration(minutes: state.focusMinutes))),
      pausedLeft: const Value(null),
    );
    await _afterChange();
  }

  /// Pasa a la fase siguiente si la actual ya terminó. Lo llama el reloj
  /// cada segundo y también al volver a la app.
  Future<void> tick() async {
    var changed = false;
    // Un while: si la app estuvo cerrada, pudo terminar el pomodoro y
    // también el descanso.
    while (state.running &&
        !state.paused &&
        state.endsAt != null &&
        !state.endsAt!.isAfter(_now)) {
      changed = true;
      final ended = state.endsAt!;
      if (state.phase == PomodoroPhase.focus) {
        await _saveSession(state.focusMinutes);
        final done = state.completedInRow + 1;
        final next = state.copyWith(completedInRow: done);
        state = next.copyWith(
          phase: PomodoroPhase.rest,
          phaseStartedAt: Value(ended),
          endsAt: Value(ended.add(Duration(minutes: next.currentRestMinutes))),
          lastSavedMinutes: Value(state.focusMinutes),
        );
      } else {
        state = PomodoroState(
          courseId: state.courseId,
          topicId: state.topicId,
          focusMinutes: state.focusMinutes,
          restMinutes: state.restMinutes,
          completedInRow: state.completedInRow,
          lastSavedMinutes: state.lastSavedMinutes,
        );
      }
    }
    if (changed) await _afterChange();
  }

  /// Ya se mostró el aviso de lo guardado.
  void clearSavedNotice() {
    if (state.lastSavedMinutes == null) return;
    state = state.copyWith(lastSavedMinutes: const Value(null));
  }

  Future<void> _saveSession(int minutes) async {
    final start = state.phaseStartedAt ?? _now;
    await ref
        .read(databaseProvider)
        .saveStudySession(
          StudySessionsCompanion.insert(
            courseId: Value(state.courseId),
            topicId: Value(state.topicId),
            start: start,
            minutes: minutes,
            isPomodoro: const Value(true),
          ),
        );
  }

  Future<void> _afterChange() async {
    _startTicker();
    await _persist();
    await _scheduleAlert();
  }
}
