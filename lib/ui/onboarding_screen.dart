import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/demo_seed.dart';
import '../providers.dart';
import 'backup_screen.dart';
import 'common.dart';
import 'profile_screen.dart';
import 'theme/app_theme.dart';
import 'theme/theme_picker.dart';

/// La primera pantalla: qué es la app, el color que quieres y cómo empezar.
///
/// El tema todavía no tiene dónde guardarse (no hay carrera), así que se
/// aplica solo aquí y se guarda al crear la carrera o cargar el ejemplo.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  AppThemeKey _theme = AppThemeKey.bosque;

  ThemeData _themeData(BuildContext context) =>
      buildTheme(_theme, MediaQuery.platformBrightnessOf(context));

  void _start() {
    final theme = _theme;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Theme(
          data: _themeData(context),
          child: ProfileScreen(initialTheme: theme),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedTheme(
      data: _themeData(context),
      child: Builder(builder: _body),
    );
  }

  Widget _body(BuildContext context) {
    final p = Brand.of(context);
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final top = MediaQuery.paddingOf(context).top;
    final lightBar =
        ThemeData.estimateBrightnessForColor(p.hero) == Brightness.dark;

    Widget pill(IconData icon, String label) => Container(
      padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
      decoration: BoxDecoration(
        color: p.heroTile,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: p.onHero),
          const SizedBox(width: 5),
          Text(label, style: text.labelMedium?.copyWith(color: p.onHero)),
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightBar ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: EdgeInsets.fromLTRB(24, top + 32, 24, 28),
              decoration: BoxDecoration(
                color: p.hero,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: p.heroTile,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Image.asset(
                      'assets/icon/foreground.png',
                      color: p.onHero,
                      semanticLabel: 'Ícono de CicloPE',
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'CicloPE',
                    style: w(
                      text.displaySmall,
                      700,
                    ).copyWith(color: p.onHero, letterSpacing: -1),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tus notas, tu horario y tu avance de carrera. '
                    'Todo queda en tu teléfono.',
                    style: text.bodyLarge?.copyWith(color: p.onHeroMuted),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      pill(Icons.calculate_outlined, 'Notas'),
                      pill(Icons.calendar_today_outlined, 'Horario'),
                      pill(Icons.style_outlined, 'Estudio'),
                      pill(Icons.account_tree_outlined, 'Malla'),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader('Elige tu color'),
                    ThemePicker(
                      selected: _theme,
                      onSelected: (k) => setState(() => _theme = k),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Lo puedes cambiar después en tu perfil.',
                      style: text.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Configurar mi carrera'),
                    onPressed: _start,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => seedDemoData(
                      ref.read(databaseProvider),
                      theme: _theme.name,
                    ),
                    child: const Text('Probar con datos de ejemplo'),
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    icon: const Icon(Icons.restore_outlined, size: 18),
                    label: const Text('Ya tengo una copia de seguridad'),
                    onPressed: () => importBackup(context, ref),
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
