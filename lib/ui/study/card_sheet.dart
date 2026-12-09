import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../providers.dart';
import '../agenda/course_picker.dart';
import '../common.dart';

/// Crear o editar una tarjeta. Al crear se puede seguir con la siguiente
/// sin cerrar la hoja, o pegar varias de una vez.
Future<void> showCardSheet(
  BuildContext context, {
  Flashcard? existing,
  int? courseId,
  int? topicId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      _CardSheet(existing: existing, courseId: courseId, topicId: topicId),
);

/// "pregunta | respuesta" o pregunta y respuesta separadas por un tab, una
/// por línea.
List<(String, String)> parseCardLines(String text) => [
  for (final line in text.split('\n')) ?_split(line),
];

/// El tab y la barra mandan (son inequívocos); si no hay, se corta en el
/// primer " - " o ": " que aparezca.
(String, String)? _split(String line) {
  (String, String)? at(int i, int len) {
    if (i <= 0) return null;
    final front = line.substring(0, i).trim();
    final back = line.substring(i + len).trim();
    return front.isEmpty || back.isEmpty ? null : (front, back);
  }

  for (final sep in ['\t', '|']) {
    final i = line.indexOf(sep);
    if (i >= 0) return at(i, sep.length);
  }
  final weak = [
    for (final sep in [' - ', ': '])
      if (line.indexOf(sep) case final i when i > 0) (i, sep.length),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return weak.isEmpty ? null : at(weak.first.$1, weak.first.$2);
}

class _CardSheet extends ConsumerStatefulWidget {
  const _CardSheet({this.existing, this.courseId, this.topicId});
  final Flashcard? existing;
  final int? courseId;
  final int? topicId;

  @override
  ConsumerState<_CardSheet> createState() => _CardSheetState();
}

class _CardSheetState extends ConsumerState<_CardSheet> {
  late final Flashcard? c = widget.existing;
  late int? _courseId = c?.courseId ?? widget.courseId;
  late int? _topicId = c?.topicId ?? widget.topicId;
  late final _front = TextEditingController(text: c?.front ?? '');
  late final _back = TextEditingController(text: c?.back ?? '');
  final _bulk = TextEditingController();
  final _frontFocus = FocusNode();
  bool _many = false;
  int _added = 0;

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    _bulk.dispose();
    _frontFocus.dispose();
    super.dispose();
  }

  FlashcardsCompanion _companion(String front, String back) =>
      FlashcardsCompanion(
        id: c == null ? const Value.absent() : Value(c!.id),
        courseId: Value(_courseId),
        topicId: Value(_topicId),
        front: Value(front),
        back: Value(back),
      );

  Future<void> _save({required bool another}) async {
    final db = ref.read(databaseProvider);
    if (_many) {
      final pairs = parseCardLines(_bulk.text);
      if (pairs.isEmpty) {
        snack(context, 'Escribe una por línea: pregunta | respuesta');
        return;
      }
      await db.transaction(() async {
        for (final (f, b) in pairs) {
          await db.saveFlashcard(_companion(f, b));
        }
      });
      if (!mounted) return;
      snack(
        context,
        pairs.length == 1
            ? '1 tarjeta nueva.'
            : '${pairs.length} tarjetas nuevas.',
      );
      Navigator.pop(context);
      return;
    }
    final front = _front.text.trim();
    final back = _back.text.trim();
    if (front.isEmpty || back.isEmpty) {
      snack(context, 'Escribe la pregunta y la respuesta.');
      return;
    }
    await db.saveFlashcard(_companion(front, back));
    if (!mounted) return;
    if (another && c == null) {
      setState(() {
        _added++;
        _front.clear();
        _back.clear();
      });
      _frontFocus.requestFocus();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final study = ref.watch(studyProvider).value;
    final topics = _courseId == null || study == null
        ? const <Topic>[]
        : study.topicsOf(_courseId!);
    final preview = _many ? parseCardLines(_bulk.text).length : 0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c != null
                      ? 'Editar tarjeta'
                      : _added > 0
                      ? 'Nueva tarjeta ($_added lista${_added == 1 ? '' : 's'})'
                      : 'Nueva tarjeta',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (c == null)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Una')),
                    ButtonSegment(value: true, label: Text('Varias')),
                  ],
                  selected: {_many},
                  onSelectionChanged: (v) => setState(() => _many = v.first),
                ),
            ],
          ),
          const SizedBox(height: 12),
          CoursePicker(
            value: _courseId,
            onChanged: (v) => setState(() {
              _courseId = v;
              _topicId = null;
            }),
          ),
          if (topics.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: topics.any((t) => t.id == _topicId)
                  ? _topicId
                  : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tema (opcional)'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Sin tema'),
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
          const SizedBox(height: 12),
          if (_many) ...[
            TextField(
              controller: _bulk,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Una por línea',
                hintText:
                    '¿Qué es la mediana? | El valor del medio\n'
                    'Fórmula de la media | Suma ÷ cantidad',
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Separa la pregunta de la respuesta con "|" o con un tab '
                '(sirve copiar dos columnas de una hoja de cálculo).'
                '${preview > 0 ? ' Se crearán $preview.' : ''}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ] else ...[
            TextField(
              controller: _front,
              focusNode: _frontFocus,
              autofocus: c == null,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Pregunta'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _back,
              minLines: 2,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Respuesta'),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (c != null)
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Borrar'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      title: '¿Borrar esta tarjeta?',
                      message: 'Se pierde también su historial de repaso.',
                      action: 'Borrar',
                    );
                    if (!ok) return;
                    await ref.read(databaseProvider).deleteFlashcard(c!.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              if (c != null) const SizedBox(width: 12),
              if (c == null && !_many) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => _save(another: true),
                    child: const Text('Guardar y otra'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => _save(another: false),
                  child: const Text('Guardar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
