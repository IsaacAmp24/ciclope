import '../data/database.dart';
import 'grade_calculator.dart';

/// Un componente con sus notas, listo para mostrar y calcular.
class ComponentView {
  ComponentView(this.component, List<Grade> grades)
    : scores = List.generate(component.count, (slot) {
        for (final g in grades) {
          if (g.slot == slot) return g.score;
        }
        return null;
      });

  final GradeComponent component;
  final List<double?> scores;

  ComponentInput get input => ComponentInput(
    name: component.name,
    weight: component.weight,
    count: component.count,
    dropLowest: component.dropLowest,
    scores: scores,
  );
}

/// Qué tan en riesgo está un curso que se está llevando.
enum Risk { none, watch, high, lost }

class CourseView {
  CourseView({
    required this.course,
    required this.components,
    required this.rules,
  }) : grades = CourseGrades(components.map((c) => c.input).toList());

  final Course course;
  final List<ComponentView> components;
  final GradeRules rules;
  final CourseGrades grades;

  bool get hasFormula => components.isNotEmpty;

  /// Nota final: la escrita a mano o la calculada si no falta nada.
  double? get finalGrade {
    if (course.manualFinalGrade != null) return course.manualFinalGrade;
    if (hasFormula && !grades.hasPending) return grades.finalAssuming(0);
    return null;
  }

  /// Nota a mostrar en listas: la final, o el promedio de lo rendido.
  double? get displayGrade => finalGrade ?? grades.currentAverage;

  Needed get toPass => grades.neededFor(rules.passingThreshold);

  Risk get risk {
    if (course.status != CourseStatus.enCurso || !hasFormula) return Risk.none;
    final current = grades.currentAverage;
    final need = toPass;
    if (need is NotReachable) return Risk.lost;
    if (need is NeedScore && need.score > 15) return Risk.high;
    if (current != null && !rules.passes(current)) return Risk.high;
    if (need is NeedScore && need.score > 12.5) return Risk.watch;
    return Risk.none;
  }
}

class CycleView {
  CycleView(this.cycle, this.courses);

  final Cycle cycle;
  final List<CourseView> courses;

  int get credits => courses.fold(0, (s, c) => s + c.course.credits);

  /// Promedio ponderado del ciclo: usa la nota final si existe y, si no,
  /// el promedio de lo rendido hasta ahora.
  double? get average => weightedAverage([
    for (final c in courses)
      if (c.course.status != CourseStatus.retirado && c.displayGrade != null)
        CreditedGrade(grade: c.displayGrade!, credits: c.course.credits),
  ]);

  /// Semana actual y total de semanas, si el ciclo tiene fechas.
  (int, int)? weekOf(DateTime day) {
    final start = cycle.startDate;
    final end = cycle.endDate;
    if (start == null || end == null || end.isBefore(start)) return null;
    final total = (end.difference(start).inDays / 7).ceil().clamp(1, 60);
    final current = (day.difference(start).inDays ~/ 7 + 1).clamp(1, total);
    return (current, total);
  }
}

/// Todo lo que la app necesita saber, ya calculado.
class AcademicSnapshot {
  AcademicSnapshot({required this.career, required this.cycles});

  factory AcademicSnapshot.build({
    required Career? career,
    required List<Cycle> cycles,
    required List<Course> courses,
    required List<GradeComponent> components,
    required List<Grade> grades,
  }) {
    final rules = GradeRules(
      passingGrade: career?.passingGrade ?? 11,
      roundFinal: career?.roundFinal ?? true,
    );
    final gradesByComponent = <int, List<Grade>>{};
    for (final g in grades) {
      gradesByComponent.putIfAbsent(g.componentId, () => []).add(g);
    }
    final componentsByCourse = <int, List<ComponentView>>{};
    for (final c in components) {
      componentsByCourse
          .putIfAbsent(c.courseId, () => [])
          .add(ComponentView(c, gradesByComponent[c.id] ?? const []));
    }
    final coursesByCycle = <int, List<CourseView>>{};
    for (final c in courses) {
      coursesByCycle
          .putIfAbsent(c.cycleId, () => [])
          .add(
            CourseView(
              course: c,
              components: componentsByCourse[c.id] ?? const [],
              rules: rules,
            ),
          );
    }
    return AcademicSnapshot(
      career: career,
      cycles: [
        for (final cy in cycles)
          CycleView(cy, coursesByCycle[cy.id] ?? const []),
      ],
    );
  }

  final Career? career;
  final List<CycleView> cycles;

  GradeRules get rules => GradeRules(
    passingGrade: career?.passingGrade ?? 11,
    roundFinal: career?.roundFinal ?? true,
  );

  CycleView? get currentCycle {
    for (final c in cycles) {
      if (c.cycle.isCurrent) return c;
    }
    return null;
  }

  Iterable<CourseView> get allCourses => cycles.expand((c) => c.courses);

  CourseView? courseById(int id) {
    for (final c in allCourses) {
      if (c.course.id == id) return c;
    }
    return null;
  }

  int get approvedCredits => allCourses
      .where((c) => c.course.status == CourseStatus.aprobado)
      .fold(0, (s, c) => s + c.course.credits);

  int get totalCredits => career?.totalCredits ?? 0;

  /// Avance de la carrera por créditos aprobados (0 a 1).
  double get progress =>
      totalCredits == 0 ? 0 : (approvedCredits / totalCredits).clamp(0, 1);

  int get closedCycles => cycles.where((c) => c.cycle.isClosed).length;

  /// Promedio ponderado acumulado: cursos cerrados (aprobados y
  /// desaprobados) con nota final, ponderados por créditos.
  double? get careerAverage => weightedAverage([
    for (final c in allCourses)
      if ((c.course.status == CourseStatus.aprobado ||
              c.course.status == CourseStatus.desaprobado) &&
          c.finalGrade != null)
        CreditedGrade(grade: c.finalGrade!, credits: c.course.credits),
  ]);

  /// Cursos que se están llevando, ordenados del más al menos urgente.
  List<CourseView> get coursesNeedingAttention {
    final list =
        (currentCycle?.courses ?? const <CourseView>[])
            .where((c) => c.risk != Risk.none)
            .toList()
          ..sort((a, b) => b.risk.index.compareTo(a.risk.index));
    return list;
  }
}
