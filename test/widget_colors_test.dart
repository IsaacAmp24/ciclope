import 'package:ciclope/ui/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('cada tema le manda al widget sus colores en claro y oscuro', () {
    for (final key in AppThemeKey.values) {
      final colors = widgetColors(key);
      for (final mode in ['light', 'dark']) {
        final shades = colors[mode]! as Map<String, int>;
        expect(shades.keys, [
          'bg',
          'text',
          'secondary',
          'accent',
          'alert',
          'line',
        ], reason: '${key.name} $mode');
        // Opacos: el widget no tiene detrás el fondo de la app.
        for (final v in shades.values) {
          expect(v >> 24, 0xFF, reason: '${key.name} $mode');
        }
      }
      expect(
        (colors['light']! as Map)['accent'],
        key.palette(Brightness.light).action.toARGB32(),
      );
    }
  });
}
