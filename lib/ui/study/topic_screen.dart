import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/database.dart';
import '../../domain/course_style.dart';
import '../../domain/study.dart';
import '../../providers.dart';
import '../common.dart';
import 'card_sheet.dart';
import 'cards_screen.dart';
import 'pomodoro_screen.dart';
import 'review_screen.dart';

IconData topicIcon(TopicStatus s) => switch (s) {
  TopicStatus.pendiente => Icons.radio_button_unchecked,
  TopicStatus.estudiando => Icons.timelapse,
  TopicStatus.dominado => Icons.check_circle,
};

TopicStatus nextTopicStatus(TopicStatus s) =>
    TopicStatus.values[(s.index + 1) % TopicStatus.values.length];

Future<void> openTopic(
  BuildContext context, {
  Topic? existing,
  required int courseId,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => TopicScreen(existing: existing, courseId: courseId),
  ),
);

/// Un tema con sus apuntes, enlaces y tarjetas. Se guarda solo al salir.
class TopicScreen extends ConsumerStatefulWidget {
  const TopicScreen({super.key, this.existing, required this.courseId});
  final Topic? existing;
  final int courseId;

  @override
  ConsumerState<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends ConsumerState<TopicScreen> {
  late int? _id = widget.existing?.id;
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  late final _links = TextEditingController(text: widget.existing?.links);
  late TopicStatus _status = widget.existing?.status ?? TopicStatus.pendiente;
  bool _dirty = false;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _links.dispose();
    super.dispose();
  }

  /// Guarda si hay título. Devuelve el id del tema (o null si no hay nada).
  Future<int?> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return _id;
    if (!_dirty && _id != null) return _id;
    _id = await ref
        .read(databaseProvider)
        .saveTopic(
          TopicsCompanion(
            id: _id == null ? const Value.absent() : Value(_id!),
            courseId: Value(widget.courseId),
            title: Value(title),
            status: Value(_status),
            notes: Value(_notes.text.trim()),
            links: Value(_links.text.trim()),
            sortOrder: widget.existing == null
                ? Value(DateTime.now().millisecondsSinceEpoch ~/ 1000)
                : const Value.absent(),
          ),
        );
    _dirty = false;
    return _id;
  }

  /// Para las acciones que necesitan el tema ya creado (tarjetas, pomodoro).
  Future<int?> _ensureSaved() async {
    if (_title.text.trim().isEmpty) {
      snack(context, 'Primero ponle un nombre al tema.');
      return null;
    }
    return _save();
  }

  Future<void> _open(String link) async {
    final uri = Uri.tryParse(link.startsWith('http') ? link : 'https://$link');
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) snack(context, 'No se pudo abrir el enlace.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final study = ref.watch(studyProvider).value;
    final course = study?.courseView(widget.courseId)?.course;
    final links = _links.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.contains('.') && !l.contains(' '))
        .toList();
    final cards = _id == null || study == null
        ? const <Flashcard>[]
        : study.cardsOf(topicId: _id);
    final dueCards = _id == null || study == null
        ? 0
        : study.dueCards(DateTime.now(), topicId: _id).length;
    final minutes = _id == null || study == null
        ? 0
        : study.sessions
              .where((s) => s.topicId == _id)
              .fold(0, (a, s) => a + s.minutes);

    final accent = course == null
        ? theme.colorScheme.primary
        : courseColor(course.colorIndex);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(course?.name ?? 'Tema'),
          actions: [
            if (_id != null)
              IconButton(
                tooltip: 'Borrar tema',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await confirm(
                    context,
                    title: '¿Borrar este tema?',
                    message:
                        'Se borran sus apuntes. Las tarjetas y las horas de '
                        'estudio quedan en el curso.',
                    action: 'Borrar',
                  );
                  if (!ok || !context.mounted) return;
                  await ref.read(databaseProvider).deleteTopic(_id!);
                  _dirty = false;
                  _title.clear();
                  if (context.mounted) Navigator.pop(context);
                },
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextField(
              controller: _title,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              style: theme.textTheme.titleLarge,
              decoration: const InputDecoration(
                labelText: 'Tema',
                hintText: 'Ej. Unidad 3: Regresión lineal',
              ),
              onChanged: (_) => _dirty = true,
            ),
            const SizedBox(height: 12),
            SegmentedButton<TopicStatus>(
              // Sin íconos: con ellos "Estudiando" no entra en un celular.
              showSelectedIcon: false,
              segments: [
                for (final s in TopicStatus.values)
                  ButtonSegment(
                    value: s,
                    label: Text(s.label, maxLines: 1, softWrap: false),
                  ),
              ],
              selected: {_status},
              onSelectionChanged: (v) => setState(() {
                _status = v.first;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notes,
              minLines: 6,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Apuntes',
                hintText: 'Resumen, fórmulas, dudas para el profe…',
                alignLabelWithHint: true,
              ),
              onChanged: (_) => _dirty = true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _links,
              minLines: 2,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                labelText: 'Materiales',
                hintText:
                    'Enlaces a diapositivas, videos o libros, uno por línea',
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() => _dirty = true),
            ),
            if (links.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in links)
                    ActionChip(
                      avatar: const Icon(Icons.open_in_new, size: 16),
                      label: Text(
                        Uri.tryParse(l.startsWith('http') ? l : 'https://$l')
                                ?.host ??
                            l,
                      ),
                      onPressed: () => _open(l),
                    ),
                ],
              ),
            ],
            const SectionHeader('Estudiar este tema'),
            Card.outlined(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: IconTile(
                      icon: Icons.timer_outlined,
                      color: accent,
                    ),
                    title: const Text('Pomodoro'),
                    subtitle: Text(
                      minutes == 0
                          ? 'Aún sin horas en este tema'
                          : '${fmtMinutes(minutes)} estudiados',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final id = await _ensureSaved();
                      if (id == null || !context.mounted) return;
                      if (_status == TopicStatus.pendiente) {
                        setState(() {
                          _status = TopicStatus.estudiando;
                          _dirty = true;
                        });
                        await _save();
                      }
                      if (context.mounted) {
                        await openPomodoro(
                          context,
                          courseId: widget.courseId,
                          topicId: id,
                        );
                      }
                    },
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: IconTile(
                      icon: Icons.style_outlined,
                      color: accent,
                    ),
                    title: Text(
                      cards.isEmpty
                          ? 'Tarjetas'
                          : cards.length == 1
                          ? '1 tarjeta'
                          : '${cards.length} tarjetas',
                    ),
                    subtitle: Text(
                      cards.isEmpty
                          ? 'Convierte los apuntes en preguntas'
                          : dueCards == 0
                          ? 'Al día'
                          : '$dueCards para repasar',
                    ),
                    trailing: cards.isEmpty
                        ? TextButton(
                            onPressed: () async {
                              final id = await _ensureSaved();
                              if (id == null || !context.mounted) return;
                              await showCardSheet(
                                context,
                                courseId: widget.courseId,
                                topicId: id,
                              );
                            },
                            child: const Text('Crear'),
                          )
                        : dueCards > 0
                        ? FilledButton.tonal(
                            onPressed: () => openReview(context, topicId: _id),
                            child: const Text('Repasar'),
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: () async {
                      final id = await _ensureSaved();
                      if (id == null || !context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CardsScreen(
                            courseId: widget.courseId,
                            topicId: id,
                          ),
                        ),
                      );
                    },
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
