import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminders.dart';

/// Programa los recordatorios como notificaciones locales del teléfono.
/// No usa internet ni servidores: el sistema las muestra aunque la app
/// esté cerrada.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios',
      channelDescription: 'Clases, exámenes, entregas y resumen del día',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (_) {
      // Si no se reconoce la zona, se usa la de Lima.
      tz.setLocalLocation(tz.getLocation('America/Lima'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // El permiso se pide recién cuando la persona activa los avisos.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// Pide permiso para mostrar notificaciones. Devuelve si se concedió.
  Future<bool> requestPermission() async {
    await init();
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  /// Los recordatorios usan los ids 0…[_reminderIdLimit]; por encima van el
  /// aviso de prueba y el del pomodoro, que no se tocan al reprogramar.
  static const _reminderIdLimit = 9000;

  Future<void> _cancelReminders() async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.id < _reminderIdLimit) await _plugin.cancel(id: p.id);
    }
  }

  /// Reemplaza los recordatorios programados por [plan].
  Future<void> apply(List<PlannedReminder> plan) async {
    await init();
    await _cancelReminders();
    for (var i = 0; i < plan.length; i++) {
      final r = plan[i];
      await _plugin.zonedSchedule(
        id: i,
        scheduledDate: tz.TZDateTime.from(r.at, tz.local),
        notificationDetails: _details,
        // Sin alarmas exactas: no pide permisos especiales en Android. El
        // aviso puede llegar unos minutos tarde si el teléfono ahorra batería.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: r.title,
        body: r.body,
      );
    }
  }

  /// Un aviso de prueba en unos segundos, para comprobar que llegan.
  Future<void> sendTest() async {
    await init();
    await _plugin.zonedSchedule(
      id: testId,
      scheduledDate: tz.TZDateTime.now(tz.local)
          .add(const Duration(seconds: 5)),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Así se verán tus avisos',
      body: 'Te recordaremos tus clases, exámenes y entregas.',
    );
  }

  static const testId = 9999;

  /// Apaga los recordatorios (no el pomodoro en curso).
  Future<void> cancelAll() async {
    await init();
    await _cancelReminders();
  }

  static const pomodoroId = 9998;

  static const _studyDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'estudio',
      'Pomodoro',
      channelDescription: 'Fin de cada pomodoro y de cada descanso',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// Avisa cuando termina el pomodoro o el descanso, aunque la app esté cerrada.
  Future<void> schedulePomodoro(DateTime at, String title, String body) async {
    await init();
    await _plugin.zonedSchedule(
      id: pomodoroId,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: _studyDetails,
      // Exacto no hace falta: si llega con unos segundos de diferencia, la
      // app de todos modos cuenta el tiempo con la hora de inicio.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  Future<void> cancelPomodoro() async {
    await init();
    await _plugin.cancel(id: pomodoroId);
  }

  Future<int> pendingCount() async {
    await init();
    return (await _plugin.pendingNotificationRequests()).length;
  }
}
