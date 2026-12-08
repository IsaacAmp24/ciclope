import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/history.dart';
import '../common.dart';

/// Colores de las dos series (paleta validada para daltonismo en claro y
/// oscuro): azul para el ciclo, naranja para el acumulado.
({Color cycle, Color cumulative}) _seriesColors(Brightness b) =>
    b == Brightness.dark
    ? (cycle: const Color(0xFF338CED), cumulative: const Color(0xFFE76624))
    : (cycle: const Color(0xFF257DE0), cumulative: const Color(0xFFF47230));

/// Promedio de cada ciclo y acumulado, en una sola escala de notas.
/// Tocar un ciclo muestra sus valores.
class HistoryChart extends StatefulWidget {
  const HistoryChart({super.key, required this.records, required this.passing});
  final List<CycleRecord> records;
  final double passing;

  @override
  State<HistoryChart> createState() => _HistoryChartState();
}

class _HistoryChartState extends State<HistoryChart> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = _seriesColors(theme.brightness);
    final records = widget.records;
    final hover = _hover;

    Widget swatch(Color c, String label, {bool dot = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 18,
          height: 10,
          child: CustomPaint(painter: _SwatchPainter(c, dot)),
        ),
        const SizedBox(width: 6),
        Text(label, style: theme.textTheme.labelMedium),
      ],
    );

    final r = hover == null ? null : records[hover];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          children: [
            swatch(colors.cycle, 'Promedio del ciclo', dot: true),
            swatch(colors.cumulative, 'Acumulado'),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 24,
          child: r == null
              ? Text(
                  'Toca un ciclo para ver sus notas.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : Text(
                  '${r.cycle.name}: ciclo ${fmtGrade(r.average)}'
                  '${r.isCurrent ? ' (parcial)' : ''}'
                  '${r.isCurrent ? '' : ' · acumulado ${fmtGrade(r.cumulative)}'}',
                  style: theme.textTheme.bodyMedium,
                ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final painter = _ChartPainter(
              records: records,
              passing: widget.passing,
              hover: hover,
              cycleColor: colors.cycle,
              cumulativeColor: colors.cumulative,
              surface: theme.colorScheme.surface,
              grid: theme.colorScheme.outlineVariant,
              text: theme.textTheme.labelSmall!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              strong: theme.textTheme.labelSmall!.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            );
            void pick(Offset p) {
              final i = painter.indexAt(p.dx, box.maxWidth);
              setState(() => _hover = i == _hover ? null : i);
            }

            return Semantics(
              label:
                  'Gráfico de promedios por ciclo. ${records.map((r) => '${r.cycle.name}: ${fmtGrade(r.average)}').join('. ')}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => pick(d.localPosition),
                onHorizontalDragUpdate: (d) {
                  final i = painter.indexAt(d.localPosition.dx, box.maxWidth);
                  if (i != _hover) setState(() => _hover = i);
                },
                child: CustomPaint(
                  size: Size(box.maxWidth, 190),
                  painter: painter,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.color, this.dot);
  final Color color;
  final bool dot;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    if (dot) {
      canvas.drawCircle(Offset(size.width / 2, y), 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.color != color || old.dot != dot;
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.records,
    required this.passing,
    required this.hover,
    required this.cycleColor,
    required this.cumulativeColor,
    required this.surface,
    required this.grid,
    required this.text,
    required this.strong,
  });

  final List<CycleRecord> records;
  final double passing;
  final int? hover;
  final Color cycleColor;
  final Color cumulativeColor;
  final Color surface;
  final Color grid;
  final TextStyle text;
  final TextStyle strong;

  static const _left = 26.0;
  static const _right = 34.0;
  static const _top = 8.0;
  static const _bottom = 22.0;

  double _x(int i, double width) {
    final w = width - _left - _right;
    return records.length == 1
        ? _left + w / 2
        : _left + w * i / (records.length - 1);
  }

  int? indexAt(double dx, double width) {
    if (records.isEmpty) return null;
    var best = 0;
    for (var i = 1; i < records.length; i++) {
      if ((_x(i, width) - dx).abs() < (_x(best, width) - dx).abs()) best = i;
    }
    return best;
  }

  /// Rango del eje: lo que hay más un margen, siempre con la nota mínima.
  (double, double) get _range {
    final values = [
      passing,
      for (final r in records) ...[?r.average, if (!r.isCurrent) ?r.cumulative],
    ];
    var lo = (values.reduce(math.min) - 1).floorToDouble();
    var hi = (values.reduce(math.max) + 1).ceilToDouble();
    lo = lo.clamp(0, 18);
    hi = hi.clamp(lo + 2, 20);
    return (lo, hi);
  }

  void _label(
    Canvas canvas,
    String s,
    Offset at,
    TextStyle style, {
    TextAlign align = TextAlign.left,
    bool halo = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.center => at.dx - tp.width / 2,
      TextAlign.right => at.dx - tp.width,
      _ => at.dx,
    };
    final origin = Offset(dx, at.dy - tp.height / 2);
    if (halo) {
      // Fondo del color de la superficie para que se lea sobre las líneas.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (origin & tp.size).inflate(3),
          const Radius.circular(4),
        ),
        Paint()..color = surface,
      );
    }
    tp.paint(canvas, origin);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (records.isEmpty) return;
    final (lo, hi) = _range;
    final h = size.height - _top - _bottom;
    double y(double v) => _top + h * (1 - (v - lo) / (hi - lo));

    // Rejilla discreta, cada 2 puntos.
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var v = (lo / 2).ceil() * 2.0; v <= hi; v += 2) {
      canvas.drawLine(
        Offset(_left, y(v)),
        Offset(size.width - _right, y(v)),
        gridPaint,
      );
      _label(canvas, v.toStringAsFixed(0), Offset(0, y(v)), text);
    }

    // Nota mínima aprobatoria, punteada.
    final py = y(passing);
    final dash = Paint()
      ..color = grid
      ..strokeWidth = 1.5;
    for (var x = _left; x < size.width - _right; x += 8) {
      canvas.drawLine(Offset(x, py), Offset(x + 4, py), dash);
    }
    _label(
      canvas,
      'Aprueba ${passing.toStringAsFixed(0)}',
      Offset(size.width - _right, py - 9),
      text,
      align: TextAlign.right,
    );

    // Ciclo seleccionado.
    if (hover != null) {
      final hx = _x(hover!, size.width);
      canvas.drawLine(
        Offset(hx, _top),
        Offset(hx, _top + h),
        Paint()
          ..color = grid
          ..strokeWidth = 1,
      );
    }

    // Eje x: número de ciclo.
    for (var i = 0; i < records.length; i++) {
      _label(
        canvas,
        '${records[i].cycle.number}',
        Offset(_x(i, size.width), size.height - _bottom / 2 + 2),
        i == hover ? strong : text,
        align: TextAlign.center,
      );
    }

    final labels = <void Function()>[];
    void series(
      double? Function(CycleRecord) value,
      Color color, {
      required bool dots,
      bool labelAbove = false,
    }) {
      final path = Path();
      var started = false;
      Offset? last;
      int? lastIndex;
      for (var i = 0; i < records.length; i++) {
        final v = value(records[i]);
        if (v == null) continue;
        final p = Offset(_x(i, size.width), y(v));
        if (started) {
          path.lineTo(p.dx, p.dy);
        } else {
          path.moveTo(p.dx, p.dy);
          started = true;
        }
        last = p;
        lastIndex = i;
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      if (dots) {
        for (var i = 0; i < records.length; i++) {
          final v = value(records[i]);
          if (v == null) continue;
          final p = Offset(_x(i, size.width), y(v));
          final r = i == hover ? 6.0 : 4.5;
          // Anillo del color de fondo para separarlo de la otra línea.
          canvas.drawCircle(p, r + 2, Paint()..color = surface);
          if (records[i].isCurrent) {
            // El ciclo en curso va hueco: su promedio todavía cambia.
            canvas.drawCircle(
              p,
              r - 1,
              Paint()
                ..color = color
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2,
            );
          } else {
            canvas.drawCircle(p, r, Paint()..color = color);
          }
        }
      }
      // Etiqueta directa en el último punto (se dibuja al final, encima de
      // las dos líneas).
      if (last != null && lastIndex != null) {
        final i = lastIndex;
        final at = last;
        final text = fmtGrade(value(records[i]));
        if (labelAbove) {
          // Del lado contrario al punto de la otra serie en ese ciclo.
          final other = records[i].average;
          final below = other != null && other > value(records[i])!;
          labels.add(
            () => _label(
              canvas,
              text,
              Offset(at.dx, at.dy + (below ? 17 : -17)),
              strong,
              align: TextAlign.center,
              halo: true,
            ),
          );
        } else {
          labels.add(
            () => _label(
              canvas,
              text,
              Offset(at.dx + 9, at.dy),
              strong,
              halo: true,
            ),
          );
        }
      }
    }

    // El acumulado del ciclo en curso todavía no existe.
    series(
      (r) => r.isCurrent ? null : r.cumulative,
      cumulativeColor,
      dots: false,
      labelAbove: true,
    );
    series((r) => r.average, cycleColor, dots: true);
    for (final draw in labels) {
      draw();
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.records != records ||
      old.hover != hover ||
      old.passing != passing ||
      old.cycleColor != cycleColor ||
      old.surface != surface;
}
