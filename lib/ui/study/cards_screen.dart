import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/agenda.dart' show dateOnly;
import '../../domain/spaced_repetition.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
import 'card_sheet.dart';
import 'review_screen.dart';

/// Las tarjetas de un curso (o de un tema, o todas).
class CardsScreen extends ConsumerStatefulWidget {
  const CardsScreen({super.key, this.courseId, this.topicId});
  final int? courseId;
  final int? topicId;

  @override
  ConsumerState<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends ConsumerState<CardsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final study = ref.watch(studyProvider).value;
    final theme = Theme.of(context);
    if (study == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final now = DateTime.now();
    final course = study.courseView(widget.courseId)?.course;
    final topic = study.topics.where((t) => t.id == widget.topicId).firstOrNull;
    final all = study.cardsOf(
      courseId: widget.courseId,
      topicId: widget.topicId,
    );
    final q = _query.trim().toLowerCase();
    final cards = q.isEmpty
        ? all
        : all
              .where(
                (c) =>
                    c.front.toLowerCase().contains(q) ||
                    c.back.toLowerCase().contains(q),
              )
              .toList();
    final dueList = study.dueCards(
      now,
      courseId: widget.courseId,
      topicId: widget.topicId,
    );
    final due = dueList.length;
    final toReview = reviewSize(dueList);

    return Scaffold(
      appBar: AppBar(
        title: Text(topic?.title ?? course?.name ?? 'Todas las tarjetas'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Tarjeta'),
        onPressed: () => showCardSheet(
          context,
          courseId: widget.courseId ?? topic?.courseId,
          topicId: widget.topicId,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
              leading: IconTile(
                icon: Icons.style_outlined,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                all.isEmpty
                    ? 'Sin tarjetas todavía'
                    : due == 0
                    ? 'Al día'
                    : toReview == 1
                    ? '1 tarjeta para repasar'
                    : '$toReview tarjetas para repasar',
              ),
              subtitle: Text(
                all.isEmpty
                    ? 'Crea tus primeras tarjetas con el botón de abajo.'
                    : '${all.length} en total · '
                          '${all.where((c) => c.repetitions >= 3 && c.intervalDays >= 21).length} bien aprendidas',
              ),
              trailing: due == 0
                  ? null
                  : FilledButton(
                      onPressed: () => openReview(
                        context,
                        courseId: widget.courseId,
                        topicId: widget.topicId,
                      ),
                      child: const Text('Repasar'),
                    ),
            ),
          ),
          if (all.length > 6) ...[
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar en estas tarjetas',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ],
          const SizedBox(height: 12),
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Una tarjeta es una pregunta con su respuesta. La app te la '
                'vuelve a mostrar justo antes de que la olvides: más seguido '
                'al principio y cada vez más espaciado. Si hay un examen, se '
                'asegura de que la repases antes.\n\n'
                'Consejo: una idea por tarjeta, y en tus palabras.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (cards.isNotEmpty)
            GroupCard([for (final c in cards) _CardTile(card: c, now: now)]),
        ],
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.card, required this.now});
  final Flashcard card;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String when;
    var urgent = false;
    if (card.due == null) {
      when = 'Nueva';
      urgent = true;
    } else if (isDue(card, now)) {
      when = 'Toca hoy';
      urgent = true;
    } else {
      final d = dateOnly(card.due!).difference(dateOnly(now)).inDays;
      when = d <= 0
          ? 'Más tarde'
          : d == 1
          ? 'Mañana'
          : 'En $d días';
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(card.front, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(card.back, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        when,
        style: w(theme.textTheme.labelMedium, 600).copyWith(
          color: urgent
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: () => showCardSheet(context, existing: card),
    );
  }
}
