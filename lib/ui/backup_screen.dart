import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/backup.dart';
import '../domain/course_style.dart';
import '../providers.dart';
import 'common.dart';

/// Guardar una copia de todo en un archivo y restaurarla (por ejemplo, al
/// cambiar de teléfono).
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  final _exportButton = GlobalKey();

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final saved = await saveBackupFile(ref);
      if (saved && mounted) snack(context, 'Copia guardada.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final saved = await exportBackup(context, ref, anchor: _exportButton);
      if (saved && mounted) {
        snack(context, 'Copia guardada.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      await importBackup(context, ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Copia de seguridad')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Todo vive en tu teléfono. Guarda una copia en un archivo para '
            'pasarla a otro teléfono o tenerla a salvo.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          GroupCard([
            ListTile(
              leading: IconTile(
                icon: Icons.save_alt_outlined,
                color: theme.colorScheme.primary,
              ),
              title: const Text('Guardar una copia'),
              subtitle: Text(
                Platform.isIOS
                    ? 'En Archivos o iCloud Drive.'
                    : 'En Descargas o Google Drive.',
              ),
              enabled: !_busy,
              onTap: _save,
            ),
            ListTile(
              key: _exportButton,
              leading: IconTile(
                icon: Icons.ios_share_outlined,
                color: courseColors[2],
              ),
              title: const Text('Enviar una copia'),
              subtitle: const Text('Por correo, WhatsApp o a otro teléfono.'),
              enabled: !_busy,
              onTap: _export,
            ),
            ListTile(
              leading: IconTile(
                icon: Icons.restore_outlined,
                color: courseColors[3],
              ),
              title: const Text('Restaurar una copia'),
              subtitle: const Text('Reemplaza lo que tienes ahora.'),
              enabled: !_busy,
              onTap: _import,
            ),
          ]),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(),
            ),
          const SectionHeader('Bueno saber'),
          _Note(
            icon: Icons.cloud_done_outlined,
            text: Platform.isIOS
                ? 'Si tienes activada la copia de iCloud del iPhone, la app ya '
                      'va incluida. El archivo sirve además para pasar tus datos '
                      'a un Android.'
                : 'Si tienes activada la copia de Google del teléfono, la app ya '
                      'va incluida. El archivo sirve además para pasar tus datos '
                      'a un iPhone.',
          ),
          const _Note(
            icon: Icons.event_repeat_outlined,
            text:
                'Buen momento para guardar una copia: al cerrar cada ciclo, '
                'cuando ya están todas las notas.',
          ),
          const _Note(
            icon: Icons.lock_outline,
            text:
                'El archivo no está cifrado. Guárdalo en un lugar tuyo, no lo '
                'compartas con cualquiera.',
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Abre el "Guardar como" del sistema. Devuelve true si se guardó.
Future<bool> saveBackupFile(WidgetRef ref) async {
  final json = await Backup.export(ref.read(databaseProvider));
  final uri = await FilePicker.saveFile(
    dialogTitle: 'Guardar copia de CicloPE',
    fileName: Backup.fileName(DateTime.now()),
    bytes: utf8.encode(json),
    mimeType: 'application/json',
  );
  return uri != null;
}

/// Arma el archivo y abre la hoja de compartir del sistema. Devuelve true si
/// el usuario lo guardó o envió.
Future<bool> exportBackup(
  BuildContext context,
  WidgetRef ref, {
  GlobalKey? anchor,
}) async {
  final db = ref.read(databaseProvider);
  final json = await Backup.export(db);
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${Backup.fileName(DateTime.now())}');
  await file.writeAsString(json);

  // En iPad la hoja de compartir necesita saber de dónde sale.
  Rect? origin;
  final box = anchor?.currentContext?.findRenderObject() as RenderBox?;
  if (box != null && box.hasSize) {
    origin = box.localToGlobal(Offset.zero) & box.size;
  }
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: 'Copia de CicloPE',
      sharePositionOrigin: origin,
    ),
  );
  return result.status == ShareResultStatus.success;
}

/// Elige un archivo, muestra qué trae y, si el usuario confirma, reemplaza
/// los datos. Devuelve true si se restauró.
Future<bool> importBackup(BuildContext context, WidgetRef ref) async {
  final db = ref.read(databaseProvider);
  final picked = await FilePicker.pickFile(
    dialogTitle: 'Elige tu copia de CicloPE',
    // En Android los archivos de Drive a veces no traen el tipo JSON y el
    // filtro los escondería; la validación de abajo se encarga.
    type: Platform.isIOS ? FileType.custom : FileType.any,
    allowedExtensions: Platform.isIOS ? const ['json'] : null,
  );
  if (picked == null || !context.mounted) return false;

  final BackupContents contents;
  try {
    contents = Backup.parse(db, await picked.xFile.readAsString());
  } on BackupException catch (e) {
    if (context.mounted) snack(context, e.message);
    return false;
  } on FileSystemException {
    if (context.mounted) snack(context, 'No pudimos leer ese archivo.');
    return false;
  }
  if (!context.mounted) return false;

  final when = contents.exportedAt == null
      ? ''
      : ' del ${DateFormat("d 'de' MMMM 'de' y", 'es').format(contents.exportedAt!)}';
  final summary = [
    _plural(contents.count('courses'), 'curso', 'cursos'),
    _plural(contents.count('grades'), 'nota', 'notas'),
    _plural(contents.count('events'), 'evento', 'eventos'),
    _plural(contents.count('tasks'), 'tarea', 'tareas'),
  ].join(', ');
  final hasData = (await db.watchCareer().first) != null;
  if (!context.mounted) return false;
  final ok = await confirm(
    context,
    title: '¿Restaurar la copia$when?',
    message: hasData
        ? 'Trae $summary. Lo que tienes ahora en la app se reemplazará por esta copia.'
        : 'Trae $summary.',
    action: 'Restaurar',
  );
  if (!ok) return false;

  await Backup.restore(db, contents);
  if (context.mounted) snack(context, 'Listo, tus datos están de vuelta.');
  return true;
}

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';
