import 'package:intl/intl.dart';

import '../data/database.dart';
import 'agenda.dart';

/// Ajustes de anticipación, tal como los guarda la carrera.
class ReminderSettings {
  const ReminderSettings({
    this.classMinutes = 30,
    this.eventDays = const [1, 3],
    this.taskHours = 24,
    this.dailySummaryMinute = 7 * 60,
  });

  factory ReminderSettings.fromCareer(Career c) => ReminderSettings(
    classMinutes: c.classReminderMinutes,
    eventDays: parseDays(c.eventReminderDays),
    taskHours: c.taskReminderHours,
    dailySummaryMinute: c.dailySummaryMinute,
  );

  /// 0 = sin aviso de clases.
  final int classMinutes;

  /// Días antes de cada evento. Vacío = sin aviso.
  final List<int> eventDays;

  /// 0 = sin aviso de tareas.
  final int taskHours;

  /// Null = sin resumen diario.
  final int? dailySummaryMinute;

  static List<int> parseDays(String text) =>
      (text
          .split(',')
          .map((s) => int.tryParse(s.trim()))
          .whereType<int>()
          .where((d) => d > 0)
          .toSet()
          .toList()
        ..sort());

  static String formatDays(Iterable<int> days) =>
      (days.toSet().toList()..sort()).join(',');
}

class PlannedReminder {
  const PlannedReminder({
    required this.at,
    required this.title,
    required this.body,
  });

  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => '$at · $title · $body';
}

/// iOS guarda como máximo 64 avisos programados; dejamos margen.
const maxScheduledReminders = 60;

/// Hora a la que salen los avisos de "faltan N días".
const eventReminderMinute = 8 * 60;

String fmtTime(DateTime d) => DateFormat('h:mm a', 'es').format(d);

/// "hoy a las 3:00 p. m.", "mañana a las …", "el jueves 12 a las …".
String describeWhen(DateTime target, DateTime ref, {bool withTime = true}) {
  final days = dateOnly(target).difference(dateOnly(ref)).inDays;
  final day = switch (days) {
    -1 => 'ayer',
    0 => 'hoy',
    1 => 'mañana',
    _ => 'el ${DateFormat("EEEE d", 'es').format(target)}',
  };
  return withTime ? '$day a las ${fmtTime(target)}' : day;
}

String withArticle(EventKind k) => switch (k) {
  EventKind.examen => 'un examen',
  EventKind.practica => 'una práctica calificada',
  EventKind.exposicion => 'una exposición',
  EventKind.entrega => 'una entrega',
  EventKind.reunion => 'una reunión grupal',
  EventKind.matricula => 'matrícula',
  EventKind.estudio => 'una sesión de estudio',
  EventKind.otro => 'un evento',
};

String _minutesText(int minutes) => minutes >= 60 && minutes % 60 == 0
    ? (minutes == 60 ? '1 hora' : '${minutes ~/ 60} horas')
    : '$minutes minutos';

/// Calcula los avisos de los próximos [horizonDays] días, ordenados por hora
/// y recortados a [maxScheduledReminders]. Es puro: no toca el sistema.
List<PlannedReminder> planReminders(
  Agenda agenda,
  ReminderSettings s,
  DateTime now, {
  int horizonDays = 14,
  List<Flashcard> cards = const [],
}) {
  final out = <PlannedReminder>[];
  final today = dateOnly(now);
  final horizon = now.add(Duration(days: horizonDays));

  void add(DateTime at, String title, String body) {
    if (at.isAfter(now) && at.isBefore(horizon)) {
      out.add(PlannedReminder(at: at, title: title, body: body));
    }
  }

  // Clases y sesiones de estudio: N minutos antes.
  for (var i = 0; i <= horizonDays; i++) {
    final day = today.add(Duration(days: i));
    for (final item in agenda.itemsOn(day)) {
      if (item.kind == AgendaKind.clase &&
          !item.cancelled &&
          s.classMinutes > 0) {
        add(
          item.start.subtract(Duration(minutes: s.classMinutes)),
          'Tu clase de ${item.title} empieza en ${_minutesText(s.classMinutes)}',
          item.subtitle,
        );
      }
    }

    // Resumen del día.
    final summaryMinute = s.dailySummaryMinute;
    if (summaryMinute != null) {
      final items = agenda.itemsOn(day).where((i) => !i.cancelled && !i.isDone);
      final classes = items.where((i) => i.kind == AgendaKind.clase).length;
      final events = items.where((i) => i.kind == AgendaKind.evento).toList();
      final tasks = items.where((i) => i.kind == AgendaKind.tarea).length;
      // Tarjetas ya vistas que tocan repasar ese día (las nuevas no apuran).
      final endOfDay = day.add(const Duration(days: 1));
      final dueCards = cards
          .where((c) => c.due != null && c.due!.isBefore(endOfDay))
          .length;
      final parts = [
        if (classes > 0) '$classes ${classes == 1 ? 'clase' : 'clases'}',
        for (final e in events) e.title,
        if (tasks > 0) '$tasks ${tasks == 1 ? 'entrega' : 'entregas'}',
        if (dueCards > 0)
          '$dueCards ${dueCards == 1 ? 'tarjeta' : 'tarjetas'} por repasar',
      ];
      if (parts.isNotEmpty) {
        add(
          atMinute(day, summaryMinute),
          'Tu día',
          'Hoy: ${parts.join(' · ')}',
        );
      }
    }
  }

  // Eventos: N días antes a las 8:00. Las sesiones de estudio avisan como
  // las clases ("hoy debes repasar…").
  for (final e in agenda.events) {
    if (e.start.isBefore(now) ||
        e.start.isAfter(horizon.add(const Duration(days: 30)))) {
      continue;
    }
    final course = agenda.courseView(e.courseId)?.course.name;
    if (e.kind == EventKind.estudio) {
      if (s.classMinutes > 0 || !e.allDay) {
        add(
          e.allDay
              ? atMinute(e.start, eventReminderMinute)
              : e.start.subtract(Duration(minutes: s.classMinutes)),
          'Hoy toca estudiar',
          [e.title, ?course].join(' · '),
        );
      }
      continue;
    }
    for (final d in s.eventDays) {
      final day = dateOnly(e.start).subtract(Duration(days: d));
      final what = [
        e.title,
        if (course != null && !e.title.contains(course)) course,
      ].join(' de ');
      final when = e.allDay ? '' : ' a las ${fmtTime(e.start)}';
      add(
        atMinute(day, eventReminderMinute),
        d == 1 ? 'Mañana tienes ${withArticle(e.kind)}' : 'Faltan $d días',
        d == 1
            ? '$what$when'
            : '$what · ${describeWhen(e.start, day, withTime: !e.allDay)}',
      );
    }
  }

  // Tareas: N horas antes del vencimiento.
  if (s.taskHours > 0) {
    for (final t in agenda.tasks) {
      final due = t.due;
      if (due == null || t.status == TaskStatus.completada) continue;
      final at = due.subtract(Duration(hours: s.taskHours));
      add(at, 'Tarea pendiente: ${t.title}', 'Vence ${describeWhen(due, at)}');
    }
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(maxScheduledReminders).toList();
}
