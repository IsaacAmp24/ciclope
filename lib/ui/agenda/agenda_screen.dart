import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/agenda.dart';
import '../../domain/course_style.dart';
import '../common.dart';
import '../../providers.dart';
import '../reminders_screen.dart';
import 'agenda_tile.dart';
import 'event_form_screen.dart';
import 'session_sheet.dart';
import 'task_form_screen.dart';
import 'task_tile.dart';

enum CalendarView { dia, semana, mes }

/// Agenda: calendario (día / semana / mes) y lista de tareas.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  CalendarView _view = CalendarView.semana;
  DateTime _selected = dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _move(int dir) => setState(() {
    _selected = switch (_view) {
      CalendarView.dia => _selected.add(Duration(days: dir)),
      CalendarView.semana => _selected.add(Duration(days: 7 * dir)),
      CalendarView.mes => _addMonths(_selected, dir),
    };
  });

  @override
  Widget build(BuildContext context) {
    final agenda = ref.watch(agendaProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Recordatorios',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RemindersScreen()),
            ),
          ),
          if (_tabs.index == 0)
            TextButton(
              onPressed: () =>
                  setState(() => _selected = dateOnly(DateTime.now())),
              child: const Text('Hoy'),
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Calendario'),
            Tab(text: 'Tareas'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Agregar',
        onPressed: () => showAddSheet(
          context,
          day: _tabs.index == 0 ? _selected : null,
          taskFirst: _tabs.index == 1,
        ),
        child: const Icon(Icons.add),
      ),
      body: agenda == null
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                _calendar(context, agenda),
                TasksView(agenda: agenda),
              ],
            ),
    );
  }

  Widget _calendar(BuildContext context, Agenda agenda) {
    final theme = Theme.of(context);
    final label = switch (_view) {
      CalendarView.dia => toBeginningOfSentenceCase(
        DateFormat("EEEE d 'de' MMMM", 'es').format(_selected),
      ),
      CalendarView.semana => _weekLabel(_selected),
      CalendarView.mes => toBeginningOfSentenceCase(
        DateFormat('MMMM yyyy', 'es').format(_selected),
      ),
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<CalendarView>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: CalendarView.dia, label: Text('Día')),
                ButtonSegment(
                  value: CalendarView.semana,
                  label: Text('Semana'),
                ),
                ButtonSegment(value: CalendarView.mes, label: Text('Mes')),
              ],
              selected: {_view},
              onSelectionChanged: (v) => setState(() => _view = v.first),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Anterior',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _move(-1),
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Siguiente',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _move(1),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_view) {
            CalendarView.dia => _DayList(agenda: agenda, day: _selected),
            CalendarView.semana => _WeekList(
              agenda: agenda,
              day: _selected,
              onOpenDay: (d) => setState(() {
                _selected = d;
                _view = CalendarView.dia;
              }),
            ),
            CalendarView.mes => _MonthView(
              agenda: agenda,
              selected: _selected,
              onSelect: (d) => setState(() => _selected = d),
            ),
          },
        ),
      ],
    );
  }
}

DateTime _addMonths(DateTime d, int n) {
  final m = DateTime(d.year, d.month + n);
  final lastDay = DateTime(m.year, m.month + 1, 0).day;
  return DateTime(m.year, m.month, d.day.clamp(1, lastDay));
}

DateTime _mondayOf(DateTime d) =>
    dateOnly(d).subtract(Duration(days: d.weekday - 1));

String _weekLabel(DateTime d) {
  final start = _mondayOf(d);
  final end = start.add(const Duration(days: 6));
  final f = DateFormat('d MMM', 'es');
  return '${f.format(start)} – ${f.format(end)}';
}

/// Lista de un día.
class _DayList extends StatelessWidget {
  const _DayList({required this.agenda, required this.day});
  final Agenda agenda;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final items = agenda.itemsOn(day);
    if (items.isEmpty) {
      return ListView(
        children: [
          EmptyState(
            icon: Icons.event_available_outlined,
            title: 'Día libre',
            message: 'No hay clases, eventos ni entregas este día.',
            action: FilledButton.tonalIcon(
              icon: const Icon(Icons.add),
              label: const Text('Agregar algo'),
              onPressed: () => showAddSheet(context, day: day),
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        GroupCard([for (final i in items) AgendaTile(item: i)]),
      ],
    );
  }
}

/// La semana de lunes a domingo, día por día.
class _WeekList extends StatelessWidget {
  const _WeekList({
    required this.agenda,
    required this.day,
    required this.onOpenDay,
  });
  final Agenda agenda;
  final DateTime day;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monday = _mondayOf(day);
    final today = dateOnly(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: [
        for (var i = 0; i < 7; i++)
          ...() {
            final d = monday.add(Duration(days: i));
            final items = agenda.itemsOn(d);
            final isToday = d == today;
            return [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onOpenDay(d),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                  child: Row(
                    children: [
                      Text(
                        toBeginningOfSentenceCase(
                          DateFormat('EEEE d', 'es').format(d),
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: isToday ? theme.colorScheme.primary : null,
                        ),
                      ),
                      if (isToday) ...[
                        const SizedBox(width: 8),
                        _Pill(text: 'Hoy', color: theme.colorScheme.primary),
                      ],
                      const Spacer(),
                      if (items.isEmpty)
                        Text(
                          'Libre',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (items.isNotEmpty)
                GroupCard([
                  for (final it in items) AgendaTile(item: it, dense: true),
                ]),
            ];
          }(),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
    ),
  );
}

/// Cuadrícula del mes con puntos por día y la lista del día elegido debajo.
class _MonthView extends StatelessWidget {
  const _MonthView({
    required this.agenda,
    required this.selected,
    required this.onSelect,
  });
  final Agenda agenda;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = DateTime(selected.year, selected.month);
    final gridStart = _mondayOf(first);
    final daysInMonth = DateTime(selected.year, selected.month + 1, 0).day;
    final rows = ((first.weekday - 1 + daysInMonth) / 7).ceil();
    final today = dateOnly(DateTime.now());
    final items = agenda.itemsOn(selected);

    Widget cell(DateTime d) {
      final inMonth = d.month == selected.month;
      final isSel = d == dateOnly(selected);
      final isToday = d == today;
      final dayItems = agenda.itemsOn(d);
      final hasClass = dayItems.any(
        (i) => i.kind == AgendaKind.clase && !i.cancelled,
      );
      // Puntos: lo que no es clase (exámenes, entregas, tareas, ciclo).
      final marks = dayItems
          .where((i) => i.kind != AgendaKind.clase)
          .take(3)
          .toList();
      final fg = isSel
          ? scheme.onPrimary
          : !inMonth
          ? scheme.onSurfaceVariant.withValues(alpha: 0.4)
          : isToday
          ? scheme.primary
          : scheme.onSurface;
      return InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onSelect(d),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSel ? scheme.primary : null,
                border: isToday && !isSel
                    ? Border.all(color: scheme.primary)
                    : null,
              ),
              child: Text(
                '${d.day}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: fg,
                  fontWeight: hasClass && inMonth ? FontWeight.w600 : null,
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 6,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 2,
                children: [
                  for (final m in marks)
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: inMonth
                            ? agendaColor(context, m)
                            : agendaColor(context, m).withValues(alpha: 0.35),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final w in weekdayShort)
                      Expanded(
                        child: Center(
                          child: Text(w, style: theme.textTheme.labelSmall),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                for (var r = 0; r < rows; r++)
                  SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        for (var c = 0; c < 7; c++)
                          Expanded(
                            child: cell(
                              gridStart.add(Duration(days: r * 7 + c)),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(
            toBeginningOfSentenceCase(
              DateFormat("EEEE d 'de' MMMM", 'es').format(selected),
            ),
            style: theme.textTheme.titleSmall,
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Nada este día.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          GroupCard([for (final i in items) AgendaTile(item: i, dense: true)]),
      ],
    );
  }
}

/// Tareas agrupadas por cuándo vencen.
class TasksView extends StatelessWidget {
  const TasksView({super.key, required this.agenda});
  final Agenda agenda;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = dateOnly(now);
    final weekEnd = today.add(const Duration(days: 8));
    final overdue = <Task>[],
        todayT = <Task>[],
        week = <Task>[],
        later = <Task>[];
    final noDate = <Task>[], done = <Task>[];
    for (final t in agenda.tasks) {
      final due = t.due;
      if (t.status == TaskStatus.completada) {
        done.add(t);
      } else if (due == null) {
        noDate.add(t);
      } else if (due.isBefore(now)) {
        overdue.add(t);
      } else if (dateOnly(due) == today) {
        todayT.add(t);
      } else if (due.isBefore(weekEnd)) {
        week.add(t);
      } else {
        later.add(t);
      }
    }
    int byDue(Task a, Task b) => a.due!.compareTo(b.due!);
    for (final l in [overdue, todayT, week, later]) {
      l.sort(byDue);
    }
    final epoch = DateTime(2000);
    done.sort(
      (a, b) => (b.completedAt ?? epoch).compareTo(a.completedAt ?? epoch),
    );

    if (agenda.tasks.isEmpty) {
      return ListView(
        children: [
          EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Sin tareas por ahora',
            message: 'Anota informes, lecturas y trabajos grupales; te avisamos antes de que venzan.',
            action: FilledButton.tonalIcon(
              icon: const Icon(Icons.add),
              label: const Text('Nueva tarea'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TaskFormScreen()),
              ),
            ),
          ),
        ],
      );
    }

    Widget tile(Task t) => TaskTile(
      task: t,
      now: now,
      course: agenda.courseView(t.courseId)?.course,
    );
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget count(int n) => Text(
      '$n',
      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: muted),
    );
    List<Widget> group(String title, List<Task> tasks) => tasks.isEmpty
        ? const []
        : [
            SectionHeader(title, trailing: count(tasks.length)),
            GroupCard([for (final t in tasks) tile(t)]),
          ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: [
        ...group('Vencidas', overdue),
        ...group('Hoy', todayT),
        ...group('Esta semana', week),
        ...group('Más adelante', later),
        ...group('Sin fecha', noDate),
        if (done.isNotEmpty) ...[
          const SizedBox(height: 20),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              title: Text('Completadas · ${done.length}'),
              shape: const Border(),
              collapsedShape: const Border(),
              children: [for (final t in done) tile(t)],
            ),
          ),
        ],
      ],
    );
  }
}

/// Hoja "¿Qué quieres agregar?".
Future<void> showAddSheet(
  BuildContext context, {
  DateTime? day,
  int? courseId,
  bool taskFirst = false,
}) {
  final nav = Navigator.of(context);
  void push(Widget w) => nav.push(MaterialPageRoute<void>(builder: (_) => w));
  final options = [
    (
      courseColors[1],
      Icons.event_outlined,
      'Evento',
      'Examen, exposición, reunión, entrega…',
      () => push(EventFormScreen(initialDay: day, initialCourseId: courseId)),
    ),
    (
      courseColors[3],
      Icons.assignment_outlined,
      'Tarea',
      'Algo que tienes que hacer y entregar',
      () => push(TaskFormScreen(initialDay: day, initialCourseId: courseId)),
    ),
    (
      courseColors[2],
      Icons.auto_stories_outlined,
      'Sesión de estudio',
      'Bloque para repasar un curso',
      () => push(
        EventFormScreen(
          initialDay: day,
          initialCourseId: courseId,
          initialKind: EventKind.estudio,
        ),
      ),
    ),
    (
      courseColors[0],
      Icons.school_outlined,
      'Clase del horario',
      'Se repite cada semana durante el ciclo',
      () => showSessionSheet(context, courseId: courseId),
    ),
  ];
  if (taskFirst) options.insert(0, options.removeAt(1));
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GroupCard([
              for (final (color, icon, title, subtitle, action) in options)
                ListTile(
                  leading: IconTile(icon: icon, color: color),
                  title: Text(title),
                  subtitle: Text(subtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(sheet);
                    action();
                  },
                ),
            ]),
          ],
        ),
      ),
    ),
  );
}
