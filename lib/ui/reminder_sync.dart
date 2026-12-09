import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/home_widget_service.dart';
import '../data/notification_service.dart';
import '../domain/agenda.dart';
import '../domain/reminders.dart';
import '../providers.dart';
import 'theme/app_theme.dart';

/// Mantiene los avisos y el widget de la pantalla de inicio al día: los
/// rehace cuando cambia algo (una clase, un examen, una tarea, los ajustes) y
/// cada vez que la app vuelve a primer plano, porque solo se programan los
/// próximos 14 días.
class ReminderSync extends ConsumerStatefulWidget {
  const ReminderSync({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ReminderSync> createState() => _ReminderSyncState();
}

class _ReminderSyncState extends ConsumerState<ReminderSync> {
  Timer? _debounce;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<Agenda>>(
      agendaProvider,
      (_, next) => _schedule(),
      fireImmediately: true,
    );
    // Las tarjetas que tocan entran en el resumen del día.
    ref.listenManual(
      studyProvider.select((v) => v.value?.cards),
      (_, _) => _schedule(),
    );
    _lifecycle = AppLifecycleListener(onResume: _schedule);
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), _sync);
  }

  Future<void> _sync() async {
    final value = ref.read(agendaProvider);
    if (value.isLoading) return;
    final agenda = value.value;
    await HomeWidgetService.instance.update(
      agenda,
      colors: widgetColors(AppThemeKey.of(agenda?.snapshot.career?.theme)),
    );
    final career = agenda?.snapshot.career;
    if (agenda == null || career == null) return;
    final service = NotificationService.instance;
    try {
      if (!career.notificationsEnabled) {
        await service.cancelAll();
        return;
      }
      final plan = planReminders(
        agenda,
        ReminderSettings.fromCareer(career),
        DateTime.now(),
        cards: ref.read(studyProvider).value?.cards ?? const [],
      );
      await service.apply(plan);
    } catch (e) {
      debugPrint('No se pudieron programar los recordatorios: $e');
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
