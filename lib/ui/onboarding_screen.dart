import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/demo_seed.dart';
import '../providers.dart';
import 'backup_screen.dart';
import 'profile_screen.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/icon/icon.png',
                  width: 76,
                  height: 76,
                  semanticLabel: 'Ícono de CicloPE',
                ),
              ),
              const SizedBox(height: 24),
              Text('CicloPE', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(
                'Tus cursos, notas y avance de carrera en un solo lugar. '
                'Todo se guarda en tu teléfono y funciona sin internet.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(flex: 2),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Configurar mi carrera'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => seedDemoData(ref.read(databaseProvider)),
                  child: const Text('Probar con datos de ejemplo'),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.restore_outlined, size: 18),
                  label: const Text('Ya tengo una copia de seguridad'),
                  onPressed: () => importBackup(context, ref),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
