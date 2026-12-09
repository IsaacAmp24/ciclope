import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/study.dart';
import '../../providers.dart';
import '../common.dart';
import 'pomodoro_screen.dart';
import 'review_screen.dart';

/// En Hoy: cuánto estudiaste hoy, la meta de la semana y lo que toca repasar.
class TodayStudyCard extends ConsumerWidget {
  const TodayStudyCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final study = ref.watch(studyProvider).value;
    if (study == null || study.career == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = study.minutesOn(now);
    final week = study.minutesThisWeek(now);
    final goal = study.weeklyGoal;
    final due = study.dueCards(now);
    final toReview = reviewSize(due);
    final next = study.priorities(now).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pomodoro como atajo en el encabezado, igual que en la ficha del curso.
        SectionHeader(
          'Estudio',
          trailing: TextButton.icon(
            icon: const Icon(Icons.timer_outlined, size: 18),
            label: const Text('Pomodoro'),
            onPressed: () =>
                openPomodoro(context, courseId: next?.course.course.id),
          ),
        ),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 12, toReview > 0 ? 4 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  today == 0
                      ? 'Hoy aún no estudias'
                      : 'Hoy llevas ${fmtMinutes(today)}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    'Semana: ${fmtMinutes(week)} de ${fmtMinutes(goal)}',
                    if (toReview > 0)
                      '$toReview ${toReview == 1 ? 'tarjeta' : 'tarjetas'} para hoy',
                    if (next != null)
                      'Próximo: ${withCourse(next.event.title, next.course.course.name)}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: goal == 0 ? 0 : (week / goal).clamp(0, 1),
                    minHeight: 6,
                  ),
                ),
                if (toReview > 0)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => openReview(context),
                      child: const Text('Repasar'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
