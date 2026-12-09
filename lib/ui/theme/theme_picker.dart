import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../providers.dart';
import 'app_theme.dart';

/// El selector de Perfil: el tema se aplica al tocarlo, sin "Guardar".
class CareerThemePicker extends ConsumerWidget {
  const CareerThemePicker({super.key, required this.careerId});
  final int careerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ThemePicker(
      selected: AppThemeKey.of(
        ref.watch(snapshotProvider).value?.career?.theme,
      ),
      onSelected: (k) => ref
          .read(databaseProvider)
          .saveCareer(
            CareersCompanion(id: Value(careerId), theme: Value(k.name)),
          ),
    );
  }
}

/// Los temas de color en una fila.
class ThemePicker extends StatelessWidget {
  const ThemePicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });
  final AppThemeKey selected;
  final ValueChanged<AppThemeKey> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = selected;
    final brightness = Theme.of(context).brightness;
    final text = Theme.of(context).textTheme;
    final ink = Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final k in AppThemeKey.values)
          Semantics(
            button: true,
            selected: k == current,
            label: 'Tema ${k.label}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(k),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: k == current ? ink : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: _Swatch(p: k.palette(brightness)),
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: Text(
                      k.label,
                      style: w(text.labelSmall, k == current ? 700 : 500),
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

/// Un círculo con el color de la cabecera y una gota del acento.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.p});
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(color: p.hero, shape: BoxShape.circle),
      alignment: const Alignment(0.55, 0.55),
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: p.accent,
          shape: BoxShape.circle,
          border: Border.all(color: p.hero, width: 2),
        ),
      ),
    );
  }
}
