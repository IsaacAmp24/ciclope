import 'dart:convert';
import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/agenda.dart';
import '../domain/widget_snapshot.dart';

/// Le deja al widget de la pantalla de inicio lo que tiene que mostrar.
///
/// iOS: el widget vive en otro proceso y lee el JSON del App Group.
/// Android: lo lee de las preferencias que comparte home_widget.
class HomeWidgetService {
  HomeWidgetService._();
  static final instance = HomeWidgetService._();

  /// Tiene que coincidir con los entitlements de Runner y del widget.
  static const appGroupId = 'group.io.github.isaacamp24.ciclope';
  static const iOSKind = 'MiVidaWidget';
  static const androidProvider =
      'io.github.isaacamp24.ciclope.MiVidaWidgetProvider';
  static const dataKey = 'snapshot';

  bool _ready = false;
  String? _last;

  Future<void> _init() async {
    if (_ready) return;
    if (Platform.isIOS) await HomeWidget.setAppGroupId(appGroupId);
    _ready = true;
  }

  /// [colors] son los del tema elegido (ver `widgetColors`).
  Future<void> update(Agenda? agenda, {Map<String, Object?>? colors}) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    final now = DateTime.now();
    final snapshot = {...buildWidgetSnapshot(agenda, now), 'theme': ?colors};
    final json = jsonEncode(snapshot);
    // generatedAt cambia siempre; comparamos el resto para no despertar al
    // widget sin motivo.
    final key = jsonEncode({...snapshot, 'generatedAt': 0});
    if (key == _last) return;
    try {
      await _init();
      await HomeWidget.saveWidgetData<String>(dataKey, json);
      await HomeWidget.updateWidget(
        iOSName: iOSKind,
        qualifiedAndroidName: androidProvider,
      );
      if (Platform.isAndroid) {
        // iOS arma su línea de tiempo solo; en Android le pedimos que se
        // redibuje cuando empieza o termina cada clase y a medianoche.
        await HomeWidget.scheduleWidgetUpdates(
          _refreshTimes(snapshot, now),
          qualifiedAndroidName: androidProvider,
        );
      }
      _last = key;
    } catch (e) {
      debugPrint('No se pudo actualizar el widget: $e');
    }
  }

  static List<DateTime> _refreshTimes(
    Map<String, Object?> snapshot,
    DateTime now,
  ) {
    final times = <DateTime>{};
    for (var i = 1; i <= 7; i++) {
      times.add(dateOnly(now).add(Duration(days: i)));
    }
    for (final c in (snapshot['classes'] as List? ?? const [])) {
      final m = c as Map<String, Object?>;
      times
        ..add(DateTime.fromMillisecondsSinceEpoch(m['start']! as int))
        ..add(DateTime.fromMillisecondsSinceEpoch(m['end']! as int));
    }
    return (times.where((t) => t.isAfter(now)).toList()..sort())
        .take(60)
        .toList();
  }
}
