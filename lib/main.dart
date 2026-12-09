import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Se quita en _Root, cuando ya se leyó la base de datos.
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  await initializeDateFormatting('es');
  runApp(const ProviderScope(child: MiVidaApp()));
}
