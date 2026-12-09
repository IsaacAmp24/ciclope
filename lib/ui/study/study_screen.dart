import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/pomodoro.dart';
import '../../domain/agenda.dart' show dateOnly;
import '../../domain/course_style.dart';
import '../../domain/reminders.dart';
import '../../domain/study.dart';
import '../../providers.dart';
import '../agenda/agenda_tile.dart' show eventIcon;
import '../agenda/course_agenda_section.dart' show CountdownLabel;
import '../agenda/session_sheet.dart' show weekdayShort;
import '../common.dart';
import '../theme/app_theme.dart';
import '../courses/course_detail_screen.dart';
import 'cards_screen.dart';
import 'habit_sheet.dart';
import 'log_study_sheet.dart';
import 'pomodoro_screen.dart';
import 'review_screen.dart';
import 'search_screen.dart';

/// La pestaña Estudio.
class StudyScreen extends ConsumerWidget {
  const StudyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final study = ref.watch(studyProvider).value;
    if (study == null || study.career == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final due = study.dueCards(now);
    final priorities = study.priorities(now);
    final habits = study.habitWeeks(now);
    final byCourse = study.weekByCourse(now);
    final recent = study.sessions.take(8).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Estudio'),
        actions: [
          IconButton(
            tooltip: 'Buscar en apuntes y tarjetas',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const StudySearchScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          const _RunningPomodoro(),
          _WeekCard(study: study, now: now),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Pomodoro'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => openPomodoro(
                    context,
                    courseId: priorities.firstOrNull?.course.course.id,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text('Registrar'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => showLogStudySheet(context),
                ),
              ),
            ],
          ),
          const SectionHeader('Tarjetas'),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
              titleTextStyle: w(
                theme.textTheme.bodyMedium,
                600,
              ).copyWith(color: theme.colorScheme.onSurface),
              subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              leading: _IconTile(
                icon: Icons.style_outlined,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                study.cards.isEmpty
                    ? 'Aún no tienes tarjetas'
                    : due.isEmpty
                    ? 'Todo repasado por hoy'
                    : reviewSize(due) == 1
                    ? '1 tarjeta para hoy'
                    : '${reviewSize(due)} tarjetas para hoy',
              ),
              subtitle: Text(
                study.cards.isEmpty
                    ? 'Créalas desde un curso o un tema'
                    : '${study.cards.length} en total',
              ),
              trailing: due.isEmpty
                  ? const Icon(Icons.chevron_right)
                  : FilledButton(
                      onPressed: () => openReview(context),
                      child: const Text('Repasar'),
                    ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const CardsScreen()),
              ),
            ),
          ),
          if (priorities.isNotEmpty) ...[
            const SectionHeader('Prioridades'),
            for (final p in priorities) _PriorityTile(p: p),
          ],
          SectionHeader(
            'Hábitos',
            trailing: TextButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Hábito'),
              onPressed: () => showHabitSheet(context),
            ),
          ),
          if (habits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Leer, repasar, dormir bien: márcalos cada día y ve tu semana.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            GroupCard([for (final h in habits) _HabitRow(week: h, now: now)]),
          if (byCourse.isNotEmpty) ...[
            const SectionHeader('Esta semana por curso'),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  children: [
                    for (final (id, minutes) in byCourse)
                      _CourseBar(
                        course: study.courseView(id)?.course,
                        minutes: minutes,
                        max: byCourse.first.$2,
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (recent.isNotEmpty) ...[
            const SectionHeader('Lo último'),
            GroupCard([
              for (final s in recent) _SessionTile(session: s, study: study),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Aviso arriba si hay un pomodoro corriendo, con el tiempo que falta.
class _RunningPomodoro extends ConsumerStatefulWidget {
  const _RunningPomodoro();

  @override
  ConsumerState<_RunningPomodoro> createState() => _RunningPomodoroState();
}

class _RunningPomodoroState extends ConsumerState<_RunningPomodoro> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(pomodoroProvider).running) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(pomodoroProvider);
    if (!p.running) return const SizedBox.shrink();
    final study = ref.watch(studyProvider).value;
    final course = study?.courseView(p.courseId)?.course;
    final left = p.remaining(DateTime.now());
    final time =
        '${left.inMinutes.toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card.filled(
        margin: EdgeInsets.zero,
        color: theme.colorScheme.primaryContainer,
        child: ListTile(
          leading: Icon(
            p.phase == PomodoroPhase.rest
                ? Icons.self_improvement
                : Icons.timer,
            color: theme.colorScheme.onPrimaryContainer,
          ),
          title: Text(
            p.phase == PomodoroPhase.rest
                ? 'Descanso'
                : course?.name ?? 'Pomodoro en curso',
          ),
          subtitle: Text(p.paused ? 'En pausa · $time' : 'Faltan $time'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openPomodoro(context),
        ),
      ),
    );
  }
}

class _WeekCard extends ConsumerWidget {
  const _WeekCard({required this.study, required this.now});
  final StudyData study;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final week = study.minutesThisWeek(now);
    final goal = study.weeklyGoal;
    final days = study.weekDays(now);
    final maxDay = days.fold(0, (a, b) => b > a ? b : a);
    final streak = study.streak(now);
    final todayIndex = now.weekday - 1;
    final reached = week >= goal;

    final p = Brand.of(context);
    final text = theme.textTheme;
    return Material(
      color: p.hero,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _editGoal(context, ref, goal),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Esta semana',
                    style: text.bodySmall?.copyWith(color: p.onHeroMuted),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.edit_outlined, size: 14, color: p.onHeroMuted),
                  const Spacer(),
                  if (streak > 1)
                    Tooltip(
                      message: 'Días seguidos estudiando',
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
                        decoration: BoxDecoration(
                          color: p.heroTile,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_fire_department,
                              size: 16,
                              color: Color(0xFFFF8A3D),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$streak días',
                              style: text.labelMedium?.copyWith(
                                color: p.onHero,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: fmtMinutes(week),
                      style: w(
                        text.displaySmall,
                        700,
                      ).copyWith(color: p.onHero, letterSpacing: -1.2),
                    ),
                    TextSpan(
                      text: '  de ${fmtMinutes(goal)}',
                      style: text.bodyMedium?.copyWith(color: p.onHeroMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: goal == 0 ? 0 : (week / goal).clamp(0, 1),
                  minHeight: 6,
                  color: p.accent,
                  backgroundColor: p.heroTile,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                reached
                    ? '¡Meta cumplida! 🎉'
                    : 'Faltan ${fmtMinutes(goal - week)}'
                          '${7 - todayIndex > 1 ? ' · ${fmtMinutes(((goal - week) / (7 - todayIndex)).ceil())} por día' : ' hoy'}',
                style: text.bodySmall?.copyWith(color: p.onHeroMuted),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 62,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Tooltip(
                              message: fmtMinutes(days[i]),
                              child: Container(
                                width: 22,
                                height: maxDay == 0
                                    ? 4
                                    : 4 + 36 * days[i] / maxDay,
                                decoration: BoxDecoration(
                                  color: i == todayIndex
                                      ? p.accent
                                      : i > todayIndex
                                      ? p.heroTile
                                      : p.onHero.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              weekdayShort[i],
                              style: text.labelSmall?.copyWith(
                                color: i == todayIndex
                                    ? p.onHero
                                    : p.onHeroMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editGoal(BuildContext context, WidgetRef ref, int goal) async {
    final career = study.career!;
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Meta de estudio por semana'),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in const [2, 3, 5, 8, 10, 15, 20])
                  ChoiceChip(
                    label: Text('$h h'),
                    selected: goal == h * 60,
                    onSelected: (_) => Navigator.pop(context, h * 60),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Text(
              'Sin contar las clases. Una regla común: 1 a 2 horas por cada '
              'hora de clase.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    await ref
        .read(databaseProvider)
        .saveCareer(
          CareersCompanion(
            id: Value(career.id),
            weeklyStudyGoalMinutes: Value(picked),
          ),
        );
  }
}

class _PriorityTile extends StatelessWidget {
  const _PriorityTile({required this.p});
  final StudyPriority p;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = p.course.course;
    final color = courseColor(c.colorIndex);
    final details = [
      p.minutesLast7Days == 0
          ? 'Sin estudio en 7 días'
          : '${fmtMinutes(p.minutesLast7Days)} en 7 días',
      if (p.totalTopics > 0)
        p.pendingTopics == 0
            ? 'todos los temas dominados'
            : '${p.pendingTopics} de ${p.totalTopics} temas por dominar',
      if (p.dueCards > 0) '${p.dueCards} tarjetas para hoy',
    ];
    final behind = p.minutesLast7Days == 0 && p.daysLeft <= 7;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _IconTile(icon: eventIcon(p.event.kind), color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.event.title, style: theme.textTheme.titleSmall),
                      Text(
                        '${c.name} · ${describeWhen(p.event.start, DateTime.now(), withTime: !p.event.allDay)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                CountdownLabel(days: p.daysLeft),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 50, top: 8),
              child: Text(
                details.join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: behind
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CourseDetailScreen(courseId: c.id),
                    ),
                  ),
                  child: const Text('Ver temas'),
                ),
                if (p.dueCards > 0)
                  TextButton(
                    onPressed: () => openReview(context, courseId: c.id),
                    child: const Text('Repasar'),
                  ),
                FilledButton.tonal(
                  onPressed: () => openPomodoro(context, courseId: c.id),
                  child: const Text('Estudiar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitRow extends ConsumerWidget {
  const _HabitRow({required this.week, required this.now});
  final HabitWeek week;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final h = week.habit;
    final today = now.weekday - 1;
    final db = ref.read(databaseProvider);
    Widget day(int i) => GestureDetector(
      // Se puede corregir cualquier día de esta semana que ya pasó.
      onTap: i > today
          ? null
          : () => db.setHabitDone(
              h.id,
              weekStart(now).add(Duration(days: i)),
              !week.days[i],
            ),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: week.days[i]
              ? theme.colorScheme.primary
              : i > today
              ? null
              : theme.colorScheme.surface,
          border: i == today && !week.days[i]
              ? Border.all(color: theme.colorScheme.primary, width: 2)
              : null,
        ),
        child: week.days[i]
            ? Icon(Icons.check, size: 17, color: theme.colorScheme.onPrimary)
            : Text(
                weekdayShort[i],
                style: theme.textTheme.labelSmall?.copyWith(
                  color: i > today
                      ? theme.colorScheme.outline
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => showHabitSheet(context, existing: h),
            child: Row(
              children: [
                _IconTile(
                  icon: habitIcon(h.iconKey),
                  color: theme.colorScheme.primary,
                  size: 32,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    h.name,
                    style: w(theme.textTheme.bodyMedium, 600),
                  ),
                ),
                Text(
                  week.reached
                      ? '¡Meta cumplida!'
                      : '${week.count} de ${h.targetPerWeek}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: week.reached
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (var i = 0; i < 7; i++) day(i)],
          ),
        ],
      ),
    );
  }
}

class _CourseBar extends StatelessWidget {
  const _CourseBar({
    required this.course,
    required this.minutes,
    required this.max,
  });

  final Course? course;
  final int minutes;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = course == null
        ? theme.colorScheme.outline
        : courseColor(course!.colorIndex);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              course?.name ?? 'Otras cosas',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  height: 8,
                  width: max == 0 ? 0 : box.maxWidth * minutes / max,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: Text(
              fmtMinutes(minutes),
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.study});
  final StudySession session;
  final StudyData study;

  @override
  Widget build(BuildContext context) {
    final course = study.courseView(session.courseId)?.course;
    final topic = study.topics
        .where((t) => t.id == session.topicId)
        .firstOrNull;
    final now = DateTime.now();
    final day = dateOnly(session.start) == dateOnly(now)
        ? 'Hoy'
        : dateOnly(session.start) ==
              dateOnly(now).subtract(const Duration(days: 1))
        ? 'Ayer'
        : fmtShortDate(session.start);
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(14, 2, 16, 2),
      leading: _IconTile(
        icon: session.isPomodoro
            ? Icons.timer_outlined
            : Icons.edit_calendar_outlined,
        color: course == null
            ? theme.colorScheme.onSurfaceVariant
            : courseColor(course.colorIndex),
      ),
      title: Text(
        [course?.name ?? 'Otras cosas', ?topic?.title].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: w(theme.textTheme.bodyMedium, 600),
      ),
      subtitle: Text(
        [
          '$day, ${fmtTime(session.start)}',
          if (session.note.isNotEmpty) session.note,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
      trailing: Text(
        fmtMinutes(session.minutes),
        style: theme.textTheme.labelLarge,
      ),
      onTap: () => showLogStudySheet(context, existing: session),
    );
  }
}

/// Ícono en un recuadro suave del mismo color.
class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color, this.size = 38});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, size: size / 2, color: color),
  );
}
