import '../data/database.dart';
import 'academic_snapshot.dart';
import 'curriculum.dart';
import 'grade_calculator.dart';

/// Un ciclo ya llevado (o el actual) con sus números.
class CycleRecord {
  CycleRecord({
    required this.view,
    required this.average,
    required this.cumulative,
    required this.creditsTaken,
    required this.creditsApproved,
    required this.approved,
    required this.failed,
    required this.withdrawn,
  });

  final CycleView view;

  /// Promedio ponderado del ciclo (parcial si el ciclo está en curso).
  final double? average;

  /// Promedio acumulado al cerrar este ciclo: cursos con nota final hasta
  /// aquí, ponderados por créditos.
  final double? cumulative;

  /// Créditos matriculados (sin contar los retirados).
  final int creditsTaken;
  final int creditsApproved;
  final int approved;
  final int failed;
  final int withdrawn;

  Cycle get cycle => view.cycle;
  bool get isCurrent => view.cycle.isCurrent && !view.cycle.isClosed;
}

/// El historial académico: ciclo por ciclo, del primero al actual.
class AcademicHistory {
  AcademicHistory._(this.snapshot, this.curriculum, this.records);

  factory AcademicHistory.build(
    AcademicSnapshot snapshot,
    Curriculum curriculum,
  ) {
    final records = <CycleRecord>[];
    final graded = <CreditedGrade>[];
    for (final cv in snapshot.cycles) {
      if (!cv.cycle.isClosed && !cv.cycle.isCurrent) continue;
      var taken = 0, approvedCredits = 0, approved = 0, failed = 0;
      var withdrawn = 0;
      for (final c in cv.courses) {
        switch (c.course.status) {
          case CourseStatus.aprobado:
            approved++;
            approvedCredits += c.course.credits;
            taken += c.course.credits;
          case CourseStatus.desaprobado:
            failed++;
            taken += c.course.credits;
          case CourseStatus.retirado:
            withdrawn++;
          case CourseStatus.enCurso || CourseStatus.pendiente:
            taken += c.course.credits;
        }
        // Mismo criterio que el promedio acumulado de la carrera.
        if ((c.course.status == CourseStatus.aprobado ||
                c.course.status == CourseStatus.desaprobado) &&
            c.finalGrade != null) {
          graded.add(
            CreditedGrade(grade: c.finalGrade!, credits: c.course.credits),
          );
        }
      }
      records.add(
        CycleRecord(
          view: cv,
          average: cv.average,
          cumulative: weightedAverage(graded),
          creditsTaken: taken,
          creditsApproved: approvedCredits,
          approved: approved,
          failed: failed,
          withdrawn: withdrawn,
        ),
      );
    }
    return AcademicHistory._(snapshot, curriculum, records);
  }

  final AcademicSnapshot snapshot;
  final Curriculum curriculum;
  final List<CycleRecord> records;

  int get approvedCourses => records.fold(0, (s, r) => s + r.approved);
  int get failedCourses => records.fold(0, (s, r) => s + r.failed);
  int get withdrawnCourses => records.fold(0, (s, r) => s + r.withdrawn);

  /// Cursos que se llevaron más de una vez.
  List<Subject> get retaken =>
      curriculum.subjects.where((s) => s.attempts.length > 1).toList();

  /// El ciclo cerrado con mejor promedio.
  CycleRecord? get bestCycle {
    CycleRecord? best;
    for (final r in records) {
      if (r.isCurrent || r.average == null) continue;
      if (best == null || r.average! > best.average!) best = r;
    }
    return best;
  }

  /// Cómo cambió el promedio acumulado en el último ciclo cerrado.
  double? get lastCumulativeChange {
    final closed = records.where((r) => !r.isCurrent).toList();
    if (closed.length < 2) return null;
    final a = closed[closed.length - 2].cumulative;
    final b = closed.last.cumulative;
    if (a == null || b == null) return null;
    return b - a;
  }
}
