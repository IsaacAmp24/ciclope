import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../providers.dart';
import '../common.dart';

const habitIcons = <String, IconData>{
  'check': Icons.check_circle_outline,
  'book': Icons.menu_book_outlined,
  'cards': Icons.style_outlined,
  'sleep': Icons.bedtime_outlined,
  'run': Icons.directions_run,
  'water': Icons.water_drop_outlined,
  'phone': Icons.phone_disabled_outlined,
  'pen': Icons.edit_note,
};

IconData habitIcon(String key) => habitIcons[key] ?? Icons.check_circle_outline;

const _suggestions = [
  ('Repasar tarjetas', 'cards', 7),
  ('Leer 20 minutos', 'book', 5),
  ('Estudiar sin el celular', 'phone', 5),
  ('Hacer ejercicio', 'run', 3),
  ('Dormir 7 horas', 'sleep', 7),
];

Future<void> showHabitSheet(BuildContext context, {Habit? existing}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HabitSheet(existing: existing),
    );

class _HabitSheet extends ConsumerStatefulWidget {
  const _HabitSheet({this.existing});
  final Habit? existing;

  @override
  ConsumerState<_HabitSheet> createState() => _HabitSheetState();
}

class _HabitSheetState extends ConsumerState<_HabitSheet> {
  late final Habit? h = widget.existing;
  late final _name = TextEditingController(text: h?.name ?? '');
  late String _icon = h?.iconKey ?? 'check';
  late int _target = h?.targetPerWeek ?? 5;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      snack(context, 'Ponle un nombre al hábito.');
      return;
    }
    await ref
        .read(databaseProvider)
        .saveHabit(
          HabitsCompanion(
            id: h == null ? const Value.absent() : Value(h!.id),
            name: Value(name),
            iconKey: Value(_icon),
            targetPerWeek: Value(_target),
          ),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(
            h == null ? 'Nuevo hábito' : 'Editar hábito',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (h == null) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (name, icon, target) in _suggestions)
                  ActionChip(
                    avatar: Icon(habitIcon(icon), size: 18),
                    label: Text(name),
                    onPressed: () => setState(() {
                      _name.text = name;
                      _icon = icon;
                      _target = target;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Hábito'),
          ),
          const SizedBox(height: 12),
          Text('Ícono', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              for (final MapEntry(:key, :value) in habitIcons.entries)
                IconButton(
                  isSelected: _icon == key,
                  style: IconButton.styleFrom(
                    backgroundColor: _icon == key
                        ? theme.colorScheme.primaryContainer
                        : null,
                  ),
                  icon: Icon(value),
                  onPressed: () => setState(() => _icon = key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text('¿Cuántos días por semana?', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                ChoiceChip(
                  label: Text(d == 7 ? 'Todos' : '$d'),
                  selected: _target == d,
                  onSelected: (_) => setState(() => _target = d),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (h != null)
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Borrar'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      title: '¿Borrar "${h!.name}"?',
                      message: 'Se borra también lo que marcaste cada día.',
                      action: 'Borrar',
                    );
                    if (!ok) return;
                    await ref.read(databaseProvider).deleteHabit(h!.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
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
