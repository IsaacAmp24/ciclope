import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/grade_calculator.dart';
import 'theme/app_theme.dart';

String fmtGrade(double? g) => g == null ? '—' : g.toStringAsFixed(1);

String fmtDate(DateTime? d) =>
    d == null ? 'Sin fecha' : DateFormat("d 'de' MMMM yyyy", 'es').format(d);

String fmtShortDate(DateTime? d) =>
    d == null ? '—' : DateFormat('d MMM', 'es').format(d);

/// Color para una nota según si aprueba.
Color gradeColor(BuildContext context, double? grade, GradeRules rules) {
  final scheme = Theme.of(context).colorScheme;
  if (grade == null) return scheme.onSurfaceVariant;
  if (!rules.passes(grade)) return scheme.error;
  if (grade >= 16) return goodColor(context);
  return scheme.onSurface;
}

/// Verde de "va bien", legible en claro y en oscuro con cualquier tema.
Color goodColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF6FCF97)
    : const Color(0xFF23845A);

/// Texto corto para "¿cuánto necesito para aprobar?".
String neededText(Needed need) => switch (need) {
  AlreadyReached() => 'Ya tienes la nota asegurada',
  NotReachable() => 'Ya no se alcanza con lo que falta',
  NeedScore(:final score) =>
    'Necesitas ${score.toStringAsFixed(1)} en lo que falta',
};

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Tarjeta blanca con filas separadas por líneas finas.
class GroupCard extends StatelessWidget {
  const GroupCard(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0) const Divider(indent: 16, endIndent: 16),
              c,
            ],
          ],
        ),
      ),
    );
  }
}

/// Tarjeta pequeña con un número y su etiqueta.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.valueColor,
    this.footnote,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(height: 6),
            ],
            Text(
              value,
              style: w(
                theme.textTheme.headlineSmall,
                700,
              ).copyWith(color: valueColor, letterSpacing: -0.5),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            if (footnote != null)
              Text(
                footnote!,
                style: theme.textTheme.labelSmall?.copyWith(color: muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Fila de [MetricTile] con la misma altura.
class MetricRow extends StatelessWidget {
  const MetricRow({super.key, required this.children, this.spacing = 10});
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing,
        children: [for (final c in children) Expanded(child: c)],
      ),
    );
  }
}

/// Pantalla vacía con una invitación a actuar.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Valida y convierte una nota escrita (acepta coma o punto).
double? parseGrade(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || value < 0 || value > maxGrade) return null;
  return value;
}

final gradeInputFormatter = FilteringTextInputFormatter.allow(
  RegExp(r'^\d{0,2}([.,]\d{0,2})?'),
);

/// Resultado del diálogo de nota.
sealed class GradeDialogResult {
  const GradeDialogResult();
}

class GradeSet extends GradeDialogResult {
  const GradeSet(this.score);
  final double score;
}

class GradeCleared extends GradeDialogResult {
  const GradeCleared();
}

Future<GradeDialogResult?> showGradeDialog(
  BuildContext context, {
  required String title,
  double? initial,
}) {
  final controller = TextEditingController(
    text: initial == null ? '' : _trimZeros(initial),
  );
  String? error;
  return showDialog<GradeDialogResult>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        void submit() {
          final value = parseGrade(controller.text);
          if (value == null) {
            setState(() => error = 'Escribe una nota de 0 a 20');
            return;
          }
          Navigator.pop(context, GradeSet(value));
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [gradeInputFormatter],
            decoration: InputDecoration(
              labelText: 'Nota (0 a 20)',
              hintText: '14.5',
              errorText: error,
            ),
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            onSubmitted: (_) => submit(),
          ),
          actions: [
            if (initial != null)
              TextButton(
                onPressed: () => Navigator.pop(context, const GradeCleared()),
                child: const Text('Quitar nota'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: submit, child: const Text('Guardar')),
          ],
        );
      },
    ),
  );
}

String _trimZeros(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Eliminar',
  // Borrar o reemplazar datos va en rojo; cerrar un ciclo o separar un
  // intento no pierde nada y usa el color del tema.
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<DateTime?> pickDate(BuildContext context, DateTime? initial) =>
    showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

void snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Ícono sobre un cuadrado redondeado del mismo color, suave.
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    required this.color,
    this.size = 38,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, size: size / 2, color: color),
  );
}

/// Botón "Guardar" de la barra superior de un formulario.
class SaveAction extends StatelessWidget {
  const SaveAction({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
      child: const Text('Guardar'),
    ),
  );
}
