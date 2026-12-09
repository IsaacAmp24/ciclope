import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/curriculum.dart';
import '../../providers.dart';

Future<void> showPrerequisitesSheet(BuildContext context, Subject subject) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PrerequisitesSheet(subjectId: subject.id),
    );

class _PrerequisitesSheet extends ConsumerStatefulWidget {
  const _PrerequisitesSheet({required this.subjectId});
  final int subjectId;

  @override
  ConsumerState<_PrerequisitesSheet> createState() =>
      _PrerequisitesSheetState();
}

class _PrerequisitesSheetState extends ConsumerState<_PrerequisitesSheet> {
  Set<int>? _selected;
  final _credits = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _credits.dispose();
    super.dispose();
  }

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  @override
  Widget build(BuildContext context) {
    final cur = ref.watch(curriculumProvider).value;
    final me = cur?.subjectOf(widget.subjectId);
    if (cur == null || me == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final selected = _selected ??= () {
      // Primera vez: lo que ya tiene guardado.
      if (me.minCredits > 0) _credits.text = '${me.minCredits}';
      return {for (final r in me.requires) r.id};
    }();
    final q = _norm(_q.trim());
    final others = [
      for (final x in cur.subjects)
        if (x != me && (q.isEmpty || _norm(x.name).contains(q))) x,
    ];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Requisitos de ${me.name}',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Marca los cursos que hay que aprobar antes. Si el curso '
                    'se repite, los requisitos valen para todos sus intentos.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _credits,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Créditos aprobados que pide (opcional)',
                      hintText: 'Ej. 150 para las prácticas',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Buscar curso',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _q = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                children: [
                  if (others.isEmpty)
                    const ListTile(title: Text('Ningún curso con ese nombre.')),
                  for (final (i, x) in others.indexed) ...[
                    if (i == 0 || others[i - 1].cycleNumber != x.cycleNumber)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Text(
                          x.cycle?.cycle.name ?? 'Sin ciclo',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    if (cur.canRequire(me, x) || selected.contains(x.id))
                      CheckboxListTile(
                        dense: true,
                        value: selected.contains(x.id),
                        title: Text(x.name),
                        subtitle: Text('${x.state.label} · ${x.credits} cr'),
                        onChanged: (v) => setState(() {
                          if (v ?? false) {
                            selected.add(x.id);
                          } else {
                            selected.remove(x.id);
                          }
                        }),
                      )
                    else
                      CheckboxListTile(
                        dense: true,
                        value: false,
                        title: Text(x.name),
                        subtitle: const Text(
                          'No puede: este curso es requisito suyo',
                        ),
                        onChanged: null,
                      ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        selected.isEmpty
                            ? 'Sin cursos previos'
                            : selected.length == 1
                            ? '1 curso marcado'
                            : '${selected.length} cursos marcados',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(140, 52),
                      ),
                      onPressed: () async {
                        await ref
                            .read(databaseProvider)
                            .setPrerequisites(
                              me.id,
                              selected,
                              minCredits: int.tryParse(_credits.text) ?? 0,
                            );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Guardar'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
