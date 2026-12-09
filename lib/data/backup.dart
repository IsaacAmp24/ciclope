import 'dart:convert';

import 'database.dart';

/// Copia de seguridad en un archivo JSON que el usuario guarda donde quiera
/// (Archivos, iCloud Drive, Google Drive, correo…).
///
/// Se guardan las filas tal como están en la base, con sus ids, para que al
/// restaurar las relaciones (curso → ciclo, nota → componente…) sigan intactas.
class Backup {
  Backup._();

  static const appId = 'ciclope';

  /// Copias hechas cuando la app se llamaba "Mi vida U": se siguen aceptando.
  static const _legacyAppIds = {'mi_vida_universitaria'};
  static const formatVersion = 1;

  /// Nombre sugerido: ciclope-2026-12-08.json
  static String fileName(DateTime now) =>
      'ciclope-${now.year}-${_two(now.month)}-${_two(now.day)}.json';

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Todo el contenido de la base como JSON.
  static Future<String> export(AppDatabase db, {DateTime? now}) async {
    final tables = <String, List<Map<String, Object?>>>{};
    for (final t in db.allTables) {
      final rows = await db
          .customSelect('SELECT * FROM "${t.actualTableName}"', readsFrom: {t})
          .get();
      tables[t.actualTableName] = [for (final r in rows) r.data];
    }
    return const JsonEncoder.withIndent(' ').convert({
      'app': appId,
      'formatVersion': formatVersion,
      'schemaVersion': db.schemaVersion,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'tables': tables,
    });
  }

  /// Lee y valida el archivo sin tocar la base. Lanza [BackupException] con un
  /// mensaje para mostrar si algo no cuadra.
  static BackupContents parse(AppDatabase db, String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const BackupException('El archivo no es una copia de CicloPE.');
    }
    if (decoded is! Map<String, Object?> ||
        !(decoded['app'] == appId || _legacyAppIds.contains(decoded['app']))) {
      throw const BackupException('El archivo no es una copia de CicloPE.');
    }
    final format = decoded['formatVersion'];
    final schema = decoded['schemaVersion'];
    if (format is! int || schema is! int) {
      throw const BackupException('La copia está incompleta o dañada.');
    }
    if (format > formatVersion || schema > db.schemaVersion) {
      throw const BackupException(
        'La copia se hizo con una versión más nueva de la app. Actualízala y vuelve a intentarlo.',
      );
    }
    final rawTables = decoded['tables'];
    if (rawTables is! Map<String, Object?>) {
      throw const BackupException('La copia está incompleta o dañada.');
    }

    final known = {for (final t in db.allTables) t.actualTableName: t};
    final tables = <String, List<Map<String, Object?>>>{};
    for (final MapEntry(:key, :value) in rawTables.entries) {
      final table = known[key];
      // Una tabla que esta versión no conoce no puede venir de una versión
      // igual o anterior: el archivo fue editado o está dañado.
      if (table == null || value is! List) {
        throw const BackupException('La copia está incompleta o dañada.');
      }
      final columns = {for (final c in table.$columns) c.name};
      final rows = <Map<String, Object?>>[];
      for (final row in value) {
        if (row is! Map<String, Object?> ||
            row.keys.any((k) => !columns.contains(k)) ||
            row.values.any((v) => v != null && v is! num && v is! String)) {
          throw const BackupException('La copia está incompleta o dañada.');
        }
        rows.add(row);
      }
      tables[key] = rows;
    }

    final exported = DateTime.tryParse('${decoded['exportedAt']}');
    return BackupContents._(tables, exported);
  }

  /// Reemplaza todo lo que hay en la base por el contenido de la copia.
  /// Si algo falla a mitad de camino no se cambia nada.
  static Future<void> restore(AppDatabase db, BackupContents contents) async {
    await db.transaction(() async {
      // Un curso puede apuntar a otro que viene después en el archivo (su
      // primer intento): las claves foráneas se revisan al confirmar.
      await db.customStatement('PRAGMA defer_foreign_keys = ON');
      for (final t in db.allTables.toList().reversed) {
        await db.customStatement('DELETE FROM "${t.actualTableName}"');
      }
      // allTables va de padres a hijos, así las claves foráneas se cumplen.
      for (final t in db.allTables) {
        for (final row in contents.tables[t.actualTableName] ?? const []) {
          if (row.isEmpty) continue;
          final names = row.keys.map((k) => '"$k"').join(', ');
          final marks = List.filled(row.length, '?').join(', ');
          await db.customStatement(
            'INSERT INTO "${t.actualTableName}" ($names) VALUES ($marks)',
            row.values.toList(),
          );
        }
      }
    });
    db.markTablesUpdated(db.allTables);
  }
}

class BackupContents {
  BackupContents._(this.tables, this.exportedAt);

  final Map<String, List<Map<String, Object?>>> tables;
  final DateTime? exportedAt;

  int count(String table) => tables[table]?.length ?? 0;
}

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}
