import 'package:flutter_test/flutter_test.dart';
import 'package:mi_vida_universitaria/domain/grade_calculator.dart';

void main() {
  group('Caso de la propuesta: 9.0 en el 60% evaluado', () {
    final course = CourseGrades([
      const ComponentInput(name: 'Evaluado', weight: 60, count: 1, scores: [9]),
      const ComponentInput(name: 'Final', weight: 40, count: 1),
    ]);

    test('máximo posible es 13.4', () {
      expect(course.maxPossible, closeTo(13.4, 1e-9));
    });

    test('para 18 ya no alcanza', () {
      expect(course.neededFor(18), isA<NotReachable>());
    });

    test('para aprobar con 11 y redondeo necesita 12.75 → 12.8', () {
      const rules = GradeRules(passingGrade: 11, roundFinal: true);
      final needed = course.neededFor(rules.passingThreshold);
      expect(needed, isA<NeedScore>());
      expect((needed as NeedScore).score, 12.8);
    });

    test('sin redondeo necesita 14.0', () {
      const rules = GradeRules(passingGrade: 11, roundFinal: false);
      final needed = course.neededFor(rules.passingThreshold) as NeedScore;
      expect(needed.score, 14.0);
    });

    test('evaluado 60%, promedio actual 9', () {
      expect(course.evaluatedWeight, closeTo(60, 1e-9));
      expect(course.currentAverage, closeTo(9, 1e-9));
    });
  });

  group('Eliminación de la nota más baja', () {
    test('4 PC, se elimina la más baja', () {
      const pc = ComponentInput(
        name: 'PC',
        weight: 100,
        count: 4,
        dropLowest: 1,
        scores: [8, 14, 16, 12],
      );
      expect(pc.averageAssuming(0), closeTo(14, 1e-9));
      expect(pc.currentAverage, closeTo(14, 1e-9));
    });

    test('con una PC pendiente, sacar 0 se elimina', () {
      const pc = ComponentInput(
        name: 'PC',
        weight: 100,
        count: 4,
        dropLowest: 1,
        scores: [14, 16, 12],
      );
      expect(pc.averageAssuming(0), closeTo(14, 1e-9));
      final course = CourseGrades([pc]);
      expect(course.neededFor(14), isA<AlreadyReached>());
      expect((course.neededFor(15) as NeedScore).score, 15.0);
    });

    test('mientras falten notas, el promedio actual no elimina ninguna', () {
      const pc = ComponentInput(
        name: 'PC',
        weight: 100,
        count: 4,
        dropLowest: 1,
        scores: [8, 14],
      );
      expect(pc.currentAverage, closeTo(11, 1e-9));
      expect(pc.evaluatedFraction, closeTo(0.5, 1e-9));
    });
  });

  group('Curso completo', () {
    final course = CourseGrades([
      const ComponentInput(name: 'PC', weight: 30, count: 2, scores: [12, 14]),
      const ComponentInput(name: 'Parcial', weight: 30, count: 1, scores: [10]),
      const ComponentInput(name: 'Final', weight: 40, count: 1, scores: [11]),
    ]);

    test('promedio final y redondeo', () {
      expect(course.hasPending, isFalse);
      expect(course.finalAssuming(0), closeTo(11.3, 1e-9));
      const rules = GradeRules();
      expect(rules.passes(course.finalAssuming(0)), isTrue);
    });

    test('10.5 aprueba con redondeo y no sin él', () {
      expect(const GradeRules(roundFinal: true).passes(10.5), isTrue);
      expect(const GradeRules(roundFinal: true).displayFinal(10.5), 11);
      expect(const GradeRules(roundFinal: false).passes(10.5), isFalse);
    });
  });

  test('pesos que no suman 100 se normalizan', () {
    final course = CourseGrades([
      const ComponentInput(name: 'A', weight: 20, count: 1, scores: [10]),
      const ComponentInput(name: 'B', weight: 20, count: 1, scores: [20]),
    ]);
    expect(course.weightsAreComplete, isFalse);
    expect(course.finalAssuming(0), closeTo(15, 1e-9));
  });

  test('promedio ponderado por créditos', () {
    final avg = weightedAverage(const [
      CreditedGrade(grade: 16, credits: 4),
      CreditedGrade(grade: 12, credits: 2),
    ]);
    expect(avg, closeTo(14.666666, 1e-5));
    expect(weightedAverage(const []), isNull);
  });
}
