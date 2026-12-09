import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';
import 'ui/onboarding_screen.dart';
import 'ui/reminder_sync.dart';
import 'ui/shell.dart';
import 'ui/theme/app_theme.dart';

class MiVidaApp extends ConsumerWidget {
  const MiVidaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = AppThemeKey.of(
      ref.watch(snapshotProvider).value?.career?.theme,
    );
    return MaterialApp(
      title: 'CicloPE',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(key, Brightness.light),
      darkTheme: buildTheme(key, Brightness.dark),
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _Root(),
    );
  }
}

/// Muestra la bienvenida si todavía no hay carrera; si no, la app.
class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(snapshotProvider);
    // La pantalla de inicio morada sigue hasta que los datos están listos.
    if (!snapshot.isLoading) FlutterNativeSplash.remove();
    return snapshot.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No se pudieron leer tus datos.\n$e',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      data: (s) => s.career == null
          ? const OnboardingScreen()
          : const ReminderSync(child: Shell()),
    );
  }
}
