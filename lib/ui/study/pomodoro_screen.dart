import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/notification_service.dart';
import '../../data/pomodoro.dart';
import '../../domain/agenda.dart' show dateOnly;
import '../../domain/course_style.dart';
import '../../domain/study.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';

/// Abre el pomodoro. Si ya hay uno en curso, muestra ese.
Future<void> openPomodoro(
  BuildContext context, {
  int? courseId,
  int? topicId,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => PomodoroScreen(courseId: courseId, topicId: topicId),
  ),
);

class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key, this.courseId, this.topicId});
  final int? courseId;
  final int? topicId;

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen> {
  Timer? _redraw;
  late int? _courseId;
  late int? _topicId;
  int? _focus;
  int? _rest;

  @override
  void initState() {
    super.initState();
    final p = ref.read(pomodoroProvider);
    _courseId = widget.courseId ?? p.courseId;
    _topicId = widget.courseId == null ? p.topicId : widget.topicId;
    _redraw = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _redraw?.cancel();
    super.dispose();
  }

  Future<void> _start(Career? career) async {
    final focus = _focus ?? career?.pomodoroMinutes ?? 25;
    final rest = _rest ?? career?.breakMinutes ?? 5;
    // Recordamos la duración elegida para la próxima vez.
    if (career != null &&
        (focus != career.pomodoroMinutes || rest != career.breakMinutes)) {
      await ref
          .read(databaseProvider)
          .saveCareer(
            CareersCompanion(
              id: Value(career.id),
              pomodoroMinutes: Value(focus),
              breakMinutes: Value(rest),
            ),
          );
    }
    // Para el aviso de "terminó". Si no lo da, el pomodoro funciona igual.
    unawaited(NotificationService.instance.requestPermission());
    await ref
        .read(pomodoroProvider.notifier)
        .start(
          courseId: _courseId,
          topicId: _topicId,
          focusMinutes: focus,
          restMinutes: rest,
        );
  }

  Future<void> _stop(PomodoroState p) async {
    final controller = ref.read(pomodoroProvider.notifier);
    final minutes = p.elapsed(DateTime.now()).inMinutes;
    if (p.phase != PomodoroPhase.focus || minutes < 1) {
      await controller.stop(save: false);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Terminar el pomodoro?'),
        content: Text('Llevas ${fmtMinutes(minutes)} de estudio.'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, 'discard'),
            child: const Text('Descartar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Seguir'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    final saved = await controller.stop(save: choice == 'save');
    if (saved > 0 && mounted) {
      snack(context, 'Guardado: ${fmtMinutes(saved)} de estudio.');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pomodoroProvider.select((p) => p.lastSavedMinutes), (_, m) {
      if (m == null) return;
      snack(context, '¡Bien! ${fmtMinutes(m)} más de estudio.');
      ref.read(pomodoroProvider.notifier).clearSavedNotice();
    });
    final p = ref.watch(pomodoroProvider);
    final study = ref.watch(studyProvider).value;
    final career = study?.career;
    final theme = Theme.of(context);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Pomodoro')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (!p.running)
              ..._setup(study, career, theme)
            else
              ..._running(p, study, theme, now),
            const SizedBox(height: 24),
            if (study != null) _TodaySummary(study: study, now: now),
          ],
        ),
      ),
    );
  }

  List<Widget> _setup(StudyData? study, Career? career, ThemeData theme) {
    final focus = _focus ?? career?.pomodoroMinutes ?? 25;
    final rest = _rest ?? career?.breakMinutes ?? 5;
    final courses = study?.currentCourses ?? const <Course>[];
    final topics = _courseId == null || study == null
        ? const <Topic>[]
        : study
              .topicsOf(_courseId!)
              .where(
                (t) => t.status != TopicStatus.dominado || t.id == _topicId,
              )
              .toList();

    return [
      Text('¿Qué vas a estudiar?', style: w(theme.textTheme.titleMedium, 700)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final c in courses)
            ChoiceChip(
              avatar: Icon(
                courseIcon(c.iconKey),
                size: 18,
                color: courseColor(c.colorIndex),
              ),
              label: Text(c.name),
              showCheckmark: false,
              selected: _courseId == c.id,
              onSelected: (_) => setState(() {
                _courseId = c.id;
                _topicId = null;
              }),
            ),
          ChoiceChip(
            label: const Text('Otra cosa'),
            showCheckmark: false,
            selected: _courseId == null,
            onSelected: (_) => setState(() {
              _courseId = null;
              _topicId = null;
            }),
          ),
        ],
      ),
      if (topics.isNotEmpty) ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<int?>(
          initialValue: topics.any((t) => t.id == _topicId) ? _topicId : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Tema (opcional)'),
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('Todo el curso'),
            ),
            for (final t in topics)
              DropdownMenuItem<int?>(
                value: t.id,
                child: Text(t.title, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _topicId = v),
        ),
      ],
      const SizedBox(height: 20),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MinutesPicker(
                label: 'Concentración',
                options: const [15, 25, 45, 50],
                value: focus,
                onChanged: (m) => setState(() => _focus = m),
              ),
              const SizedBox(height: 14),
              _MinutesPicker(
                label: 'Descanso',
                options: const [5, 10, 15],
                value: rest,
                onChanged: (m) => setState(() => _rest = m),
              ),
              const SizedBox(height: 10),
              Text(
                'Cada $longRestEvery pomodoros, descanso de $longRestMinutes min.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        icon: const Icon(Icons.play_arrow),
        label: Text('Empezar · $focus min'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: () => _start(career),
      ),
    ];
  }

  List<Widget> _running(
    PomodoroState p,
    StudyData? study,
    ThemeData theme,
    DateTime now,
  ) {
    final course = study?.courseView(p.courseId)?.course;
    final topic = study?.topics.where((t) => t.id == p.topicId).firstOrNull;
    final focus = p.phase == PomodoroPhase.focus;
    final color = !focus
        ? theme.colorScheme.tertiary
        : course != null
        ? courseColor(course.colorIndex)
        : theme.colorScheme.primary;
    final left = p.remaining(now);
    final total = p.phaseLength.inSeconds;
    final progress = total == 0 ? 0.0 : 1 - left.inSeconds / total;
    final mm = left.inMinutes.toString().padLeft(2, '0');
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    final controller = ref.read(pomodoroProvider.notifier);

    return [
      const SizedBox(height: 8),
      Center(
        child: Text(
          focus ? (course?.name ?? 'Estudio') : 'Descanso',
          style: w(theme.textTheme.headlineSmall, 700),
          textAlign: TextAlign.center,
        ),
      ),
      if (focus && topic != null)
        Center(
          child: Text(
            topic.title,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      const SizedBox(height: 24),
      _Dial(
        progress: progress,
        big: '$mm:$ss',
        small: p.paused
            ? 'En pausa'
            : focus
            ? 'Pomodoro ${p.completedInRow + 1}'
            : p.currentRestMinutes == longRestMinutes
            ? 'Descanso largo, te lo ganaste'
            : 'Estira las piernas, toma agua',
        color: color,
      ),
      const SizedBox(height: 28),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.stop),
              label: const Text('Terminar'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => _stop(p),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: focus || p.paused
                ? FilledButton.icon(
                    icon: Icon(p.paused ? Icons.play_arrow : Icons.pause),
                    label: Text(p.paused ? 'Seguir' : 'Pausar'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: p.paused ? controller.resume : controller.pause,
                  )
                : FilledButton.icon(
                    icon: const Icon(Icons.skip_next),
                    label: const Text('Otro pomodoro'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: controller.skipRest,
                  ),
          ),
        ],
      ),
    ];
  }
}

class _Dial extends StatelessWidget {
  const _Dial({
    required this.progress,
    required this.big,
    required this.small,
    required this.color,
  });

  final double progress;
  final String big;
  final String small;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SizedBox.square(
        dimension: 260,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: progress,
              strokeWidth: 14,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    big,
                    style: w(theme.textTheme.displayMedium, 700).copyWith(
                      letterSpacing: -1.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 180,
                    child: Text(
                      small,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodaySummary extends StatelessWidget {
  const _TodaySummary({required this.study, required this.now});
  final StudyData study;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final pomodoros = study.sessions
        .where((s) => s.isPomodoro && dateOnly(s.start) == dateOnly(now))
        .length;
    return MetricRow(
      children: [
        MetricTile(
          label: 'Hoy',
          value: fmtMinutes(study.minutesOn(now)),
          footnote: pomodoros == 1 ? '1 pomodoro' : '$pomodoros pomodoros',
        ),
        MetricTile(
          label: 'Esta semana',
          value: fmtMinutes(study.minutesThisWeek(now)),
          footnote: 'Meta: ${fmtMinutes(study.weeklyGoal)}',
        ),
      ],
    );
  }
}

/// Minutos a elegir, en una fila de opciones iguales.
class _MinutesPicker extends StatelessWidget {
  const _MinutesPicker({
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<int> options;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: w(theme.textTheme.bodyMedium, 600)),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            for (final m in options)
              ButtonSegment(value: m, label: Text('$m min')),
          ],
          // Un valor guardado que no está entre las opciones no marca ninguna.
          emptySelectionAllowed: true,
          selected: {if (options.contains(value)) value},
          onSelectionChanged: (v) {
            if (v.isNotEmpty) onChanged(v.first);
          },
        ),
      ],
    );
  }
}
