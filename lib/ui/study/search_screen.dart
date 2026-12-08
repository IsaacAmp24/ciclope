import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../providers.dart';
import 'card_sheet.dart';
import 'topic_screen.dart';

/// Busca en todos los temas (título, apuntes, materiales) y tarjetas.
class StudySearchScreen extends ConsumerStatefulWidget {
  const StudySearchScreen({super.key});

  @override
  ConsumerState<StudySearchScreen> createState() => _StudySearchScreenState();
}

class _StudySearchScreenState extends ConsumerState<StudySearchScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final study = ref.watch(studyProvider).value;
    final theme = Theme.of(context);
    final result = study?.search(_q);

    Widget courseLeading(int? courseId, IconData fallback) {
      final c = study?.courseView(courseId)?.course;
      return Icon(
        c == null ? fallback : courseIcon(c.iconKey),
        color: c == null ? null : courseColor(c.colorIndex),
      );
    }

    String snippet(String text) {
      final i = text.toLowerCase().indexOf(_q.trim().toLowerCase());
      if (i < 0) return text.split('\n').first;
      final start = (i - 30).clamp(0, text.length);
      return '${start > 0 ? '…' : ''}${text.substring(start).replaceAll('\n', ' ')}';
    }

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Buscar en apuntes y tarjetas',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      body: result == null
          ? const SizedBox.shrink()
          : _q.trim().isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Escribe una palabra: busca en los temas, sus apuntes y '
                'materiales, y en las preguntas y respuestas de tus tarjetas. '
                'No importan las tildes ni las mayúsculas.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : result.topics.isEmpty && result.cards.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Nada con "${_q.trim()}".'),
            )
          : ListView(
              children: [
                if (result.topics.isNotEmpty)
                  _Header('Temas (${result.topics.length})'),
                for (final Topic t in result.topics)
                  ListTile(
                    leading: courseLeading(t.courseId, Icons.topic_outlined),
                    title: Text(t.title),
                    subtitle: Text(
                      t.notes.isEmpty
                          ? study!.courseView(t.courseId)?.course.name ?? ''
                          : snippet(t.notes),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () =>
                        openTopic(context, existing: t, courseId: t.courseId),
                  ),
                if (result.cards.isNotEmpty)
                  _Header('Tarjetas (${result.cards.length})'),
                for (final Flashcard c in result.cards)
                  ListTile(
                    leading: courseLeading(c.courseId, Icons.style_outlined),
                    title: Text(c.front),
                    subtitle: Text(
                      c.back,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => showCardSheet(context, existing: c),
                  ),
              ],
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}
