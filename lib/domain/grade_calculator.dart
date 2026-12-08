/// Cálculo de notas en el sistema vigesimal (0 a 20).
///
/// Un curso tiene componentes (por ejemplo "Prácticas calificadas 30%").
/// Cada componente tiene [ComponentInput.count] evaluaciones y puede eliminar
/// las [ComponentInput.dropLowest] notas más bajas, como es común en las
/// universidades peruanas ("se elimina la PC más baja").
library;

import 'dart:math' as math;

const double maxGrade = 20;

class ComponentInput {
  const ComponentInput({
    required this.name,
    required this.weight,
    required this.count,
    this.dropLowest = 0,
    this.scores = const [],
  });

  final String name;

  /// Peso en porcentaje (0 a 100).
  final double weight;

  /// Cantidad de evaluaciones planificadas en el componente.
  final int count;

  /// Cantidad de notas más bajas que se eliminan.
  final int dropLowest;

  /// Notas registradas. `null` = todavía no rendida. Puede tener menos
  /// elementos que [count]: los que faltan cuentan como pendientes.
  final List<double?> scores;

  int get _effectiveCount => math.max(count, 1);

  int get _kept => math.max(_effectiveCount - dropLowest, 1);

  List<double?> get _slots => List.generate(
    _effectiveCount,
    (i) => i < scores.length ? scores[i] : null,
  );

  int get pendingCount => _slots.where((s) => s == null).length;

  bool get isComplete => pendingCount == 0;

  /// Promedio del componente suponiendo que cada evaluación pendiente
  /// se rinde con [pendingScore].
  double averageAssuming(double pendingScore) {
    final values = _slots.map((s) => s ?? pendingScore).toList()
      ..sort((a, b) => b.compareTo(a));
    final kept = values.take(_kept);
    return kept.reduce((a, b) => a + b) / _kept;
  }

  /// Promedio solo con lo rendido (aplicando la eliminación de las más
  /// bajas únicamente si ya están todas las notas). `null` si no hay notas.
  double? get currentAverage {
    final taken = _slots.whereType<double>().toList();
    if (taken.isEmpty) return null;
    if (isComplete) return averageAssuming(0);
    return taken.reduce((a, b) => a + b) / taken.length;
  }

  /// Fracción del peso del componente que ya fue evaluada (0 a 1).
  double get evaluatedFraction =>
      (_effectiveCount - pendingCount) / _effectiveCount;
}

class GradeRules {
  const GradeRules({this.passingGrade = 11, this.roundFinal = true});

  /// Nota mínima aprobatoria (por ejemplo 11, o 12 en algunas
  /// universidades).
  final double passingGrade;

  /// Si el promedio final se redondea al entero (10.5 → 11).
  final bool roundFinal;

  /// Promedio sin redondear que basta para aprobar.
  double get passingThreshold => roundFinal ? passingGrade - 0.5 : passingGrade;

  double displayFinal(double raw) =>
      roundFinal ? (raw + 1e-9).roundToDouble() : raw;

  bool passes(double raw) => raw + 1e-9 >= passingThreshold;
}

/// Resultado de "¿cuánto necesito?".
sealed class Needed {
  const Needed();
}

/// Ya se alcanzó, aunque saque 0 en lo que falta.
class AlreadyReached extends Needed {
  const AlreadyReached();
}

/// No se alcanza ni con 20 en todo lo que falta.
class NotReachable extends Needed {
  const NotReachable();
}

/// Nota mínima que hay que sacar en cada evaluación pendiente.
class NeedScore extends Needed {
  const NeedScore(this.score);
  final double score;
}

class CourseGrades {
  CourseGrades(this.components);

  final List<ComponentInput> components;

  double get totalWeight => components.fold(0.0, (sum, c) => sum + c.weight);

  bool get weightsAreComplete => (totalWeight - 100).abs() < 0.01;

  bool get hasPending => components.any((c) => !c.isComplete);

  /// Porcentaje del curso ya evaluado (0 a 100).
  double get evaluatedWeight =>
      components.fold(0.0, (sum, c) => sum + c.weight * c.evaluatedFraction);

  /// Promedio final suponiendo [pendingScore] en todo lo pendiente.
  double finalAssuming(double pendingScore) {
    if (components.isEmpty) return 0;
    final weight = totalWeight == 0 ? 1 : totalWeight;
    final points = components.fold(
      0.0,
      (sum, c) => sum + c.weight * c.averageAssuming(pendingScore),
    );
    return points / weight;
  }

  /// Puntos ya asegurados: lo que queda si se saca 0 en todo lo pendiente.
  double get securedPoints => finalAssuming(0);

  /// Nota máxima que todavía se puede lograr.
  double get maxPossible => finalAssuming(maxGrade);

  /// Promedio de lo rendido hasta ahora, ponderado solo sobre lo evaluado.
  /// `null` si no hay ninguna nota.
  double? get currentAverage {
    double points = 0;
    double weight = 0;
    for (final c in components) {
      final avg = c.currentAverage;
      if (avg == null) continue;
      final w = c.weight * c.evaluatedFraction;
      points += avg * w;
      weight += w;
    }
    if (weight == 0) return null;
    return points / weight;
  }

  /// Nota mínima (igual en todas las evaluaciones pendientes) para que el
  /// promedio final llegue a [target] sin redondear.
  ///
  /// La función es creciente en la nota pendiente, incluso con eliminación
  /// de notas más bajas, así que basta una búsqueda binaria.
  Needed neededFor(double target) {
    if (!hasPending) {
      return finalAssuming(0) + 1e-9 >= target
          ? const AlreadyReached()
          : const NotReachable();
    }
    if (finalAssuming(0) + 1e-9 >= target) return const AlreadyReached();
    if (finalAssuming(maxGrade) + 1e-9 < target) return const NotReachable();
    double lo = 0, hi = maxGrade;
    for (var i = 0; i < 50; i++) {
      final mid = (lo + hi) / 2;
      if (finalAssuming(mid) + 1e-9 >= target) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    // Se redondea hacia arriba a décimas: 13.96 → 14.0.
    return NeedScore((hi * 10 - 1e-6).ceilToDouble() / 10);
  }
}

/// Un curso para promedios ponderados por créditos.
class CreditedGrade {
  const CreditedGrade({required this.grade, required this.credits});
  final double grade;
  final int credits;
}

/// Promedio ponderado por créditos. `null` si no hay créditos.
double? weightedAverage(Iterable<CreditedGrade> grades) {
  var credits = 0;
  double points = 0;
  for (final g in grades) {
    credits += g.credits;
    points += g.grade * g.credits;
  }
  if (credits == 0) return null;
  return points / credits;
}
