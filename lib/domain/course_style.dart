import 'package:material_ui/material_ui.dart';

/// Colores disponibles para los cursos. Se guardan por índice.
const courseColors = <Color>[
  Color(0xFF7C5CD6), // violeta
  Color(0xFF3B82C4), // azul
  Color(0xFF2E9E78), // verde azulado
  Color(0xFFD9822B), // naranja
  Color(0xFFD04A6E), // rosa
  Color(0xFF5B8C2A), // verde
  Color(0xFFB8860B), // mostaza
  Color(0xFF0E8C9C), // turquesa
  Color(0xFFC0392B), // rojo
  Color(0xFF6B7280), // gris
];

Color courseColor(int index) => courseColors[index % courseColors.length];

/// Íconos disponibles para los cursos. Se guardan por clave para que el
/// árbol de íconos se pueda optimizar en la compilación.
const courseIcons = <String, IconData>{
  'book': Icons.menu_book_outlined,
  'math': Icons.functions,
  'chart': Icons.bar_chart,
  'science': Icons.science_outlined,
  'code': Icons.code,
  'language': Icons.translate,
  'law': Icons.gavel_outlined,
  'health': Icons.health_and_safety_outlined,
  'money': Icons.payments_outlined,
  'people': Icons.groups_outlined,
  'psychology': Icons.psychology_outlined,
  'art': Icons.palette_outlined,
  'build': Icons.engineering_outlined,
  'world': Icons.public,
  'research': Icons.biotech_outlined,
  'talk': Icons.record_voice_over_outlined,
};

IconData courseIcon(String key) => courseIcons[key] ?? Icons.menu_book_outlined;
