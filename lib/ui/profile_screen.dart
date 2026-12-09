import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/demo_seed.dart';
import '../domain/course_style.dart';
import '../providers.dart';
import 'backup_screen.dart';
import 'common.dart';
import 'reminders_screen.dart';
import 'theme/app_theme.dart';
import 'theme/theme_picker.dart';

/// Perfil y reglas de la carrera. Si todavía no hay carrera, la crea junto
/// con todos sus ciclos.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.initialTheme});

  /// El tema que se eligió en la bienvenida, para la carrera nueva.
  final AppThemeKey? initialTheme;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _university = TextEditingController();
  final _career = TextEditingController();
  final _cycles = TextEditingController(text: '10');
  final _credits = TextEditingController(text: '200');
  final _currentCycle = TextEditingController(text: '1');
  final _passing = TextEditingController(text: '11');
  final _motto = TextEditingController();
  bool _roundFinal = true;
  DateTime? _graduation;
  Career? _existing;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final career = ref.read(snapshotProvider).value?.career;
    if (career != null) {
      _existing = career;
      _name.text = career.studentName;
      _university.text = career.university;
      _career.text = career.careerName;
      _cycles.text = '${career.totalCycles}';
      _credits.text = '${career.totalCredits}';
      _passing.text = _fmt(career.passingGrade);
      _motto.text = career.motto;
      _roundFinal = career.roundFinal;
      _graduation = career.expectedGraduation;
    }
  }

  String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  bool get _isNew => _existing == null;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final db = ref.read(databaseProvider);
    final totalCycles = int.parse(_cycles.text);
    final data = CareersCompanion(
      id: _isNew ? const Value.absent() : Value(_existing!.id),
      studentName: Value(_name.text.trim()),
      university: Value(_university.text.trim()),
      careerName: Value(_career.text.trim()),
      totalCycles: Value(totalCycles),
      totalCredits: Value(int.parse(_credits.text)),
      passingGrade: Value(parseGrade(_passing.text)!),
      roundFinal: Value(_roundFinal),
      motto: Value(_motto.text.trim()),
      expectedGraduation: Value(_graduation),
      theme: _isNew && widget.initialTheme != null
          ? Value(widget.initialTheme!.name)
          : const Value.absent(),
    );
    if (_isNew) {
      final current = int.parse(_currentCycle.text);
      await db.transaction(() async {
        final careerId = await db.saveCareer(data);
        for (var n = 1; n <= totalCycles; n++) {
          await db.saveCycle(
            CyclesCompanion.insert(
              careerId: careerId,
              number: n,
              name: 'Ciclo $n',
              isCurrent: Value(n == current),
              isClosed: Value(n < current),
            ),
          );
        }
      });
    } else {
      await db.saveCareer(data);
    }
    if (mounted) Navigator.of(context).pop();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Completa este campo' : null;

  String? _intRange(String? v, int min, int max) {
    final n = int.tryParse(v ?? '');
    if (n == null || n < min || n > max) return 'Entre $min y $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Mi carrera' : 'Perfil y carrera'),
        actions: [SaveAction(onPressed: _save)],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Tu nombre'),
              textCapitalization: TextCapitalization.words,
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _career,
              decoration: const InputDecoration(labelText: 'Carrera'),
              textCapitalization: TextCapitalization.sentences,
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _university,
              decoration: const InputDecoration(labelText: 'Universidad'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _cycles,
                    decoration: const InputDecoration(
                      labelText: 'Ciclos de la carrera',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    enabled: _isNew,
                    validator: (v) => _intRange(v, 1, 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _credits,
                    decoration: const InputDecoration(
                      labelText: 'Créditos totales',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    validator: (v) => _intRange(v, 1, 1000),
                  ),
                ),
              ],
            ),
            if (_isNew) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _currentCycle,
                decoration: const InputDecoration(
                  labelText: 'Ciclo que estás llevando',
                  helperText: 'Los ciclos anteriores quedan como cerrados.',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                validator: (v) =>
                    _intRange(v, 1, int.tryParse(_cycles.text) ?? 20),
              ),
            ],
            const SectionHeader('Reglas de calificación'),
            TextFormField(
              controller: _passing,
              decoration: const InputDecoration(
                labelText: 'Nota mínima aprobatoria',
                helperText: 'En muchas universidades es 11; en otras, 12 o 13.',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [gradeInputFormatter],
              validator: (v) =>
                  parseGrade(v ?? '') == null ? 'De 0 a 20' : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Redondear el promedio final'),
              subtitle: const Text('Con redondeo, 10.5 cuenta como 11.'),
              value: _roundFinal,
              onChanged: (v) => setState(() => _roundFinal = v),
            ),
            const SectionHeader('Motivación'),
            TextFormField(
              controller: _motto,
              decoration: const InputDecoration(
                labelText: 'Tu frase',
                hintText: 'Un ciclo a la vez.',
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            GroupCard([
              ListTile(
                leading: IconTile(
                  icon: Icons.celebration_outlined,
                  color: courseColors[3],
                ),
                title: const Text('Graduación estimada'),
                subtitle: Text(fmtDate(_graduation)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final d = await pickDate(context, _graduation);
                  if (d != null) setState(() => _graduation = d);
                },
              ),
            ]),
            if (!_isNew) ...[
              const SectionHeader('Apariencia'),
              CareerThemePicker(careerId: _existing!.id),
              const SectionHeader('Avisos'),
              GroupCard([
                ListTile(
                  leading: IconTile(
                    icon: Icons.notifications_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: const Text('Recordatorios'),
                  subtitle: Text(
                    _existing!.notificationsEnabled
                        ? 'Activados'
                        : 'Clases, exámenes, entregas y resumen del día',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RemindersScreen(),
                    ),
                  ),
                ),
              ]),
              const SectionHeader('Tus datos'),
              GroupCard([
                ListTile(
                  leading: IconTile(
                    icon: Icons.save_alt_outlined,
                    color: courseColors[2],
                  ),
                  title: const Text('Copia de seguridad'),
                  subtitle: const Text('Guardar o restaurar en un archivo'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BackupScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: IconTile(
                    icon: Icons.auto_awesome_outlined,
                    color: courseColors[0],
                  ),
                  title: const Text('Cargar datos de ejemplo'),
                  subtitle: const Text('Reemplaza todo lo que tienes.'),
                  onTap: () async {
                    final ok = await confirm(
                      context,
                      title: '¿Reemplazar tus datos?',
                      message: 'Se borrará todo lo que tienes y se cargará una carrera de ejemplo.',
                      action: 'Reemplazar',
                    );
                    if (!ok) return;
                    await seedDemoData(
                      ref.read(databaseProvider),
                      theme: _existing!.theme,
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
                ListTile(
                  leading: IconTile(
                    icon: Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Borrar todo y empezar de nuevo',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onTap: () async {
                    final ok = await confirm(
                      context,
                      title: '¿Borrar todo?',
                      message:
                          'Se eliminarán tu carrera, cursos, notas, horario, eventos y tareas. '
                          'No se puede deshacer, salvo que tengas una copia de seguridad.',
                      action: 'Borrar todo',
                    );
                    if (!ok) return;
                    await ref.read(databaseProvider).wipe();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
