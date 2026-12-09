import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/notification_service.dart';
import '../domain/agenda.dart';
import '../domain/reminders.dart';
import '../providers.dart';
import 'common.dart';
import 'theme/app_theme.dart';

/// Ajustes de avisos. Cada cambio se guarda al momento y los avisos del
/// teléfono se reprograman solos (ver ReminderSync).
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agenda = ref.watch(agendaProvider).value;
    final career = agenda?.snapshot.career;
    if (agenda == null || career == null) {
      return Scaffold(appBar: AppBar(title: const Text('Recordatorios')));
    }
    final theme = Theme.of(context);
    final db = ref.read(databaseProvider);
    final settings = ReminderSettings.fromCareer(career);
    final on = career.notificationsEnabled;

    Future<void> save(CareersCompanion c) =>
        db.saveCareer(c.copyWith(id: Value(career.id)));

    Future<void> toggle(bool v) async {
      if (v) {
        final granted = await NotificationService.instance.requestPermission();
        if (!granted) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Sin permiso no podemos avisarte. Actívalo en Ajustes > Notificaciones.',
                ),
              ),
            );
          }
          return;
        }
      }
      await save(CareersCompanion(notificationsEnabled: Value(v)));
    }

    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final plan = on
        ? planReminders(
            agenda,
            settings,
            DateTime.now(),
            cards: ref.watch(studyProvider).value?.cards ?? const [],
          )
        : const <PlannedReminder>[];

    Widget options<T>({
      required String title,
      required IconData icon,
      required List<(T, String)> values,
      required T selected,
      required ValueChanged<T> onSelected,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(title, style: w(theme.textTheme.titleSmall, 700)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (v, label) in values)
                ChoiceChip(
                  label: Text(label),
                  selected: v == selected,
                  onSelected: on ? (_) => onSelected(v) : null,
                ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Recordatorios')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
              secondary: IconTile(
                icon: on
                    ? Icons.notifications_active
                    : Icons.notifications_off_outlined,
                color: theme.colorScheme.primary,
              ),
              title: const Text('Avisos en este teléfono'),
              subtitle: const Text(
                'Funcionan sin internet, aunque la app esté cerrada.',
              ),
              value: on,
              onChanged: toggle,
            ),
          ),
          const SizedBox(height: 20),
          options<int>(
            title: 'Antes de cada clase',
            icon: Icons.school_outlined,
            values: const [
              (0, 'No'),
              (10, '10 min'),
              (15, '15 min'),
              (30, '30 min'),
              (60, '1 hora'),
            ],
            selected: settings.classMinutes,
            onSelected: (v) =>
                save(CareersCompanion(classReminderMinutes: Value(v))),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.quiz_outlined,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Antes de exámenes y eventos',
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 28, top: 2),
                  child: Text(
                    'Puedes marcar varios. Llegan a las 8:00 a. m.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (d, label) in const [
                      (1, '1 día'),
                      (2, '2 días'),
                      (3, '3 días'),
                      (7, '1 semana'),
                    ])
                      FilterChip(
                        label: Text(label),
                        selected: settings.eventDays.contains(d),
                        onSelected: on
                            ? (sel) {
                                final days = {...settings.eventDays};
                                sel ? days.add(d) : days.remove(d);
                                save(
                                  CareersCompanion(
                                    eventReminderDays: Value(
                                      ReminderSettings.formatDays(days),
                                    ),
                                  ),
                                );
                              }
                            : null,
                      ),
                  ],
                ),
              ],
            ),
          ),
          options<int>(
            title: 'Antes de que venza una tarea',
            icon: Icons.assignment_outlined,
            values: const [
              (0, 'No'),
              (2, '2 horas'),
              (6, '6 horas'),
              (24, '1 día'),
              (48, '2 días'),
            ],
            selected: settings.taskHours,
            onSelected: (v) =>
                save(CareersCompanion(taskReminderHours: Value(v))),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.wb_sunny_outlined),
            title: const Text('Resumen del día'),
            subtitle: Text(
              settings.dailySummaryMinute == null
                  ? 'Un aviso cada mañana con tus clases y pendientes'
                  : 'Cada día a las ${fmtTime(atMinute(DateTime.now(), settings.dailySummaryMinute!))}, '
                        'si hay algo',
            ),
            value: settings.dailySummaryMinute != null,
            onChanged: on
                ? (v) => save(
                    CareersCompanion(
                      dailySummaryMinute: Value(v ? 7 * 60 : null),
                    ),
                  )
                : null,
          ),
          if (settings.dailySummaryMinute != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.schedule, size: 18),
                label: const Text('Cambiar hora del resumen'),
                onPressed: on
                    ? () async {
                        final m = settings.dailySummaryMinute!;
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                        );
                        if (t != null) {
                          await save(
                            CareersCompanion(
                              dailySummaryMinute: Value(t.hour * 60 + t.minute),
                            ),
                          );
                        }
                      }
                    : null,
              ),
            ),
          if (on) ...[
            const SectionHeader('Próximos avisos'),
            if (plan.isEmpty)
              Text(
                'Nada programado en las próximas dos semanas. Agrega tu horario, exámenes o tareas.',
                style: muted,
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Text(
                  '${plan.length} programados para los próximos 14 días. '
                  'Se renuevan cada vez que abres la app.',
                  style: muted,
                ),
              ),
              GroupCard([
                for (final r in plan.take(8))
                  ListTile(
                    leading: IconTile(
                      icon: Icons.notifications_none,
                      color: theme.colorScheme.primary,
                      size: 34,
                    ),
                    title: Text(r.title),
                    subtitle: Text(
                      '${_capitalize(describeWhen(r.at, DateTime.now()))}\n${r.body}',
                    ),
                    isThreeLine: true,
                  ),
              ]),
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(Icons.send_outlined),
              label: const Text('Enviar un aviso de prueba'),
              onPressed: () async {
                await NotificationService.instance.sendTest();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Llegará en unos segundos.')),
                  );
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
