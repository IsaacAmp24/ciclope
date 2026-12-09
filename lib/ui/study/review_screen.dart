import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../domain/spaced_repetition.dart';
import '../../domain/study.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
import 'card_sheet.dart';

/// Tarjetas nuevas como máximo por sesión, para que el repaso no se vuelva
/// eterno el día que agregas un mazo grande.
const newCardsPerSession = 20;

/// Cuántas tarjetas entran en una sesión de repaso: todas las ya vistas que
/// vencieron y hasta [newCardsPerSession] nuevas.
int reviewSize(List<Flashcard> due) {
  final seen = due.where((c) => c.due != null).length;
  return seen + (due.length - seen).clamp(0, newCardsPerSession);
}

Future<void> openReview(BuildContext context, {int? courseId, int? topicId}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(courseId: courseId, topicId: topicId),
      ),
    );

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, this.courseId, this.topicId});
  final int? courseId;
  final int? topicId;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  /// Ids por repasar, en orden. Las que se olvidan vuelven al final.
  List<int>? _queue;
  int _total = 0;
  bool _revealed = false;

  /// Cómo le fue a cada tarjeta la primera vez que salió en esta sesión.
  final _firstTry = <int, ReviewRating>{};
  final _done = <int>{};

  void _build(StudyData study) {
    final now = DateTime.now();
    final due = study.dueCards(
      now,
      courseId: widget.courseId,
      topicId: widget.topicId,
    );
    final seen = due.where((c) => c.due != null).map((c) => c.id);
    final fresh = due
        .where((c) => c.due == null)
        .take(newCardsPerSession)
        .map((c) => c.id);
    _queue = [...seen, ...fresh];
    _total = _queue!.length;
  }

  Future<void> _rate(StudyData study, Flashcard card, ReviewRating r) async {
    final now = DateTime.now();
    final s = scheduleReview(
      card,
      r,
      now,
      examDay: study.nextExamOf(card.courseId, now),
    );
    await ref
        .read(databaseProvider)
        .saveFlashcard(
          FlashcardsCompanion(
            id: Value(card.id),
            ease: Value(s.ease),
            intervalDays: Value(s.intervalDays),
            repetitions: Value(s.repetitions),
            lapses: Value(s.lapses),
            due: Value(s.due),
            lastReviewed: Value(now),
          ),
        );
    setState(() {
      _queue!.removeAt(0);
      if (s.intervalDays == 0) {
        // Vuelve en esta misma sesión, después de unas cuantas.
        _queue!.insert(_queue!.length.clamp(0, 3), card.id);
      } else {
        _done.add(card.id);
      }
      _firstTry.putIfAbsent(card.id, () => r);
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final study = ref.watch(studyProvider).value;
    final theme = Theme.of(context);
    if (study == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_queue == null) _build(study);
    final course = study.courseView(widget.courseId)?.course;
    final topic = study.topics.where((t) => t.id == widget.topicId).firstOrNull;
    final title = topic?.title ?? course?.name ?? 'Repaso';

    final byId = {for (final c in study.cards) c.id: c};
    // Por si se borró alguna mientras tanto.
    _queue!.removeWhere((id) => !byId.containsKey(id));

    if (_queue!.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: _Finished(
          total: _done.length,
          again: _firstTry.values
              .where((r) => r == ReviewRating.otraVez)
              .length,
          nothingToDo: _total == 0,
          next: study
              .cardsOf(courseId: widget.courseId, topicId: widget.topicId)
              .where((c) => c.due != null && c.due!.isAfter(DateTime.now()))
              .map((c) => c.due!)
              .fold<DateTime?>(
                null,
                (a, b) => a == null || b.isBefore(a) ? b : a,
              ),
        ),
      );
    }

    final card = byId[_queue!.first]!;
    final cardCourse = study.courseView(card.courseId)?.course;
    final color = cardCourse == null
        ? theme.colorScheme.primary
        : courseColor(cardCourse.colorIndex);
    final now = DateTime.now();
    final examDay = study.nextExamOf(card.courseId, now);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Editar tarjeta',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showCardSheet(context, existing: card),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: _total == 0 ? 0 : _done.length / _total,
            color: color,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_done.length} de $_total'
                '${card.due == null ? ' · nueva' : ''}'
                '${cardCourse != null && course == null ? ' · ${cardCourse.name}' : ''}',
                style: w(
                  theme.textTheme.labelLarge,
                  600,
                ).copyWith(color: color),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _revealed = true),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: box.maxHeight - 56,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                card.front,
                                style: w(
                                  theme.textTheme.headlineSmall,
                                  700,
                                ).copyWith(letterSpacing: -0.3),
                                textAlign: TextAlign.center,
                              ),
                              if (_revealed) ...[
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: Divider(),
                                ),
                                SelectableText(
                                  card.back,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!_revealed)
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => setState(() => _revealed = true),
                  child: const Text('Mostrar respuesta'),
                )
              else
                Row(
                  spacing: 6,
                  children: [
                    for (final r in ReviewRating.values)
                      Expanded(
                        child: _RateButton(
                          rating: r,
                          next: describeInterval(
                            scheduleReview(card, r, now, examDay: examDay),
                            now,
                          ),
                          onTap: () => _rate(study, card, r),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RateButton extends StatelessWidget {
  const _RateButton({
    required this.rating,
    required this.next,
    required this.onTap,
  });

  final ReviewRating rating;
  final String next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // El tinte dice qué tan bien salió; el texto queda en las tintas del tema
    // para que se lea igual en los cinco temas y en modo oscuro.
    final tint = switch (rating) {
      ReviewRating.otraVez => scheme.error,
      ReviewRating.dificil => courseColors[3],
      ReviewRating.bien => scheme.primary,
      ReviewRating.facil => courseColors[2],
    };
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: tint.withValues(alpha: 0.16),
        foregroundColor: scheme.onSurface,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onTap,
      child: Column(
        children: [
          Text(
            rating.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: w(theme.textTheme.labelLarge, 700),
          ),
          Text(
            next,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished({
    required this.total,
    required this.again,
    required this.nothingToDo,
    required this.next,
  });

  final int total;
  final int again;
  final bool nothingToDo;
  final DateTime? next;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final when = next == null
        ? null
        : switch (next!.difference(DateTime.now()).inDays) {
            0 => 'más tarde hoy',
            1 => 'mañana',
            final d => 'en $d días',
          };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTile(
              icon: nothingToDo
                  ? Icons.check_circle_outline
                  : Icons.celebration_outlined,
              color: theme.colorScheme.primary,
              size: 72,
            ),
            const SizedBox(height: 20),
            Text(
              nothingToDo ? 'Nada que repasar por ahora' : '¡Repaso terminado!',
              style: w(theme.textTheme.headlineSmall, 700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              [
                if (!nothingToDo)
                  total == 1
                      ? 'Repasaste 1 tarjeta'
                      : 'Repasaste $total tarjetas',
                if (!nothingToDo && again > 0)
                  again == 1
                      ? '1 te costó y la volviste a ver'
                      : '$again te costaron y las volviste a ver',
                if (when != null) 'Las siguientes tocan $when',
              ].join('.\n'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}
