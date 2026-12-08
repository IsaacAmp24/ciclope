import '../data/database.dart';
import 'academic_snapshot.dart';

/// En qué está un curso de la malla, contando todos sus intentos.
enum SubjectState {
  aprobado('Aprobado'),
  enCurso('En curso'),

  /// Desaprobado o retirado en su último intento y sin otro planeado.
  porRepetir('Por volver a llevar'),

  /// Por llevar y con todos los requisitos cumplidos.
  disponible('Puedes llevarlo'),

  /// Por llevar y con algún requisito pendiente.
  bloqueado('Con requisitos pendientes');

  const SubjectState(this.label);
  final String label;
}

/// Un curso de la malla con todos sus intentos: si se desaprobó y se volvió a
/// llevar, son dos filas en la base y un solo [Subject].
class Subject {
  Subject._(this.id, this.attempts, this._cycleOf);

  /// Id del primer intento. Los requisitos se guardan con este id.
  final int id;

  /// Intentos del más antiguo al más reciente.
  final List<CourseView> attempts;
  final Map<int, CycleView> _cycleOf;

  final List<Subject> requires = [];
  final List<Subject> unlocks = [];
  late final SubjectState state;

  /// Créditos aprobados que faltan para poder llevarlo.
  int creditsMissing = 0;

  CourseView get latest => attempts.last;
  Course get course => latest.course;
  String get name => course.name;
  int get credits => course.credits;
  int get minCredits => attempts.first.course.minCredits;

  CycleView? cycleOf(CourseView attempt) => _cycleOf[attempt.course.id];
  CycleView? get cycle => cycleOf(latest);
  int get cycleNumber => cycle?.cycle.number ?? 0;

  bool get isApproved => state == SubjectState.aprobado;

  /// Intento aprobado, si hay.
  CourseView? get approvedAttempt {
    for (final a in attempts) {
      if (a.course.status == CourseStatus.aprobado) return a;
    }
    return null;
  }

  /// Requisitos que todavía no se aprueban.
  List<Subject> get missing => [
    for (final r in requires)
      if (!r.isApproved) r,
  ];

  /// Está planeado en un ciclo que no viene después de alguno de sus
  /// requisitos pendientes: así no se va a poder llevar.
  bool get isMisplaced =>
      (state == SubjectState.disponible || state == SubjectState.bloqueado) &&
      missing.any((r) => r.cycleNumber >= cycleNumber);

  /// 1 para el primer intento, 2 para el segundo…
  int attemptNumber(int courseId) {
    for (var i = 0; i < attempts.length; i++) {
      if (attempts[i].course.id == courseId) return i + 1;
    }
    return 1;
  }
}

/// La malla: todos los cursos con sus intentos, requisitos y lo que abre
/// cada uno.
class Curriculum {
  Curriculum._(this.snapshot, this.subjects, this._byCourse);

  factory Curriculum.build(
    AcademicSnapshot snapshot,
    List<CoursePrerequisite> prerequisites,
  ) {
    final cycleOf = <int, CycleView>{};
    final views = <int, CourseView>{};
    for (final cy in snapshot.cycles) {
      for (final c in cy.courses) {
        cycleOf[c.course.id] = cy;
        views[c.course.id] = c;
      }
    }

    // Primer intento de cada curso, siguiendo retakeOfId (con tope por si
    // la base quedó con un ciclo).
    int rootOf(int id) {
      var current = id;
      for (var i = 0; i < 50; i++) {
        final next = views[current]?.course.retakeOfId;
        if (next == null || !views.containsKey(next) || next == id) break;
        current = next;
      }
      return current;
    }

    final grouped = <int, List<CourseView>>{};
    for (final v in views.values) {
      grouped.putIfAbsent(rootOf(v.course.id), () => []).add(v);
    }
    int order(CourseView v) => cycleOf[v.course.id]?.cycle.number ?? 0;
    final byRoot = <int, Subject>{};
    final byCourse = <int, Subject>{};
    for (final MapEntry(:key, :value) in grouped.entries) {
      value.sort((a, b) {
        final c = order(a).compareTo(order(b));
        return c != 0 ? c : a.course.id.compareTo(b.course.id);
      });
      final s = Subject._(key, value, cycleOf);
      byRoot[key] = s;
      for (final v in value) {
        byCourse[v.course.id] = s;
      }
    }

    for (final p in prerequisites) {
      final course = byCourse[p.courseId];
      final requires = byCourse[p.requiresId];
      if (course == null || requires == null || course == requires) continue;
      if (course.requires.contains(requires)) continue;
      course.requires.add(requires);
      requires.unlocks.add(course);
    }

    final approvedCredits = snapshot.approvedCredits;
    // Primero los aprobados: los demás dependen de eso.
    for (final s in byRoot.values) {
      if (s.attempts.any((a) => a.course.status == CourseStatus.aprobado)) {
        s.state = SubjectState.aprobado;
      }
    }
    for (final s in byRoot.values) {
      if (s.attempts.any((a) => a.course.status == CourseStatus.aprobado)) {
        continue;
      }
      final last = s.latest.course.status;
      s.creditsMissing = (s.minCredits - approvedCredits).clamp(0, 100000);
      s.state = switch (last) {
        CourseStatus.enCurso => SubjectState.enCurso,
        CourseStatus.desaprobado ||
        CourseStatus.retirado => SubjectState.porRepetir,
        _ =>
          s.requires.every(
                    (r) => r.attempts.any(
                      (a) => a.course.status == CourseStatus.aprobado,
                    ),
                  ) &&
                  s.creditsMissing == 0
              ? SubjectState.disponible
              : SubjectState.bloqueado,
      };
    }

    final subjects = byRoot.values.toList()
      ..sort((a, b) {
        final c = a.cycleNumber.compareTo(b.cycleNumber);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    for (final s in subjects) {
      s.requires.sort((a, b) => a.cycleNumber.compareTo(b.cycleNumber));
      s.unlocks.sort((a, b) => a.cycleNumber.compareTo(b.cycleNumber));
    }
    return Curriculum._(snapshot, subjects, byCourse);
  }

  final AcademicSnapshot snapshot;

  /// Ordenados por el ciclo de su último intento.
  final List<Subject> subjects;
  final Map<int, Subject> _byCourse;

  Subject? subjectOf(int courseId) => _byCourse[courseId];

  List<Subject> withState(SubjectState state) =>
      subjects.where((s) => s.state == state).toList();

  /// Todo lo que [s] necesita, directa o indirectamente.
  Set<Subject> allRequirements(Subject s) {
    final seen = <Subject>{};
    void visit(Subject x) {
      for (final r in x.requires) {
        if (seen.add(r)) visit(r);
      }
    }

    visit(s);
    return seen;
  }

  /// Todo lo que se abre con [s], directa o indirectamente.
  Set<Subject> allUnlocks(Subject s) {
    final seen = <Subject>{};
    void visit(Subject x) {
      for (final u in x.unlocks) {
        if (seen.add(u)) visit(u);
      }
    }

    visit(s);
    return seen;
  }

  /// Si [candidate] puede ser requisito de [s] sin armar un círculo.
  bool canRequire(Subject s, Subject candidate) =>
      candidate != s && !allRequirements(candidate).contains(s);

  /// Otros cursos que podrían ser intentos anteriores de [courseId]: mismo
  /// nombre o mismo código, en un ciclo anterior, desaprobados o retirados.
  List<Subject> retakeCandidates(int courseId) {
    final me = _byCourse[courseId];
    if (me == null || me.attempts.length > 1) return const [];
    String norm(String s) => s.trim().toLowerCase();
    final code = norm(me.course.code);
    return [
      for (final s in subjects)
        if (s != me &&
            s.cycleNumber < me.cycleNumber &&
            !s.isApproved &&
            (s.latest.course.status == CourseStatus.desaprobado ||
                s.latest.course.status == CourseStatus.retirado) &&
            (norm(s.name) == norm(me.name) ||
                (code.isNotEmpty && norm(s.course.code) == code)))
          s,
    ];
  }

  /// La cadena de requisitos más larga entre lo que falta aprobar: marca el
  /// mínimo de ciclos que quedan (cada eslabón es un ciclo). Del primero que
  /// hay que llevar al último.
  List<Subject> longestPendingChain() {
    final depth = <Subject, int>{};
    final next = <Subject, Subject?>{};
    final visiting = <Subject>{};
    int visit(Subject s) {
      if (depth[s] case final d?) return d;
      if (!visiting.add(s)) return 0; // círculo: no debería pasar
      var best = 0;
      Subject? bestReq;
      for (final r in s.requires) {
        if (r.isApproved) continue;
        final d = visit(r);
        if (d > best) {
          best = d;
          bestReq = r;
        }
      }
      visiting.remove(s);
      next[s] = bestReq;
      return depth[s] = best + 1;
    }

    Subject? last;
    var longest = 0;
    for (final s in subjects) {
      if (s.isApproved) continue;
      final d = visit(s);
      if (d > longest) {
        longest = d;
        last = s;
      }
    }
    final chain = <Subject>[];
    for (Subject? s = last; s != null; s = next[s]) {
      chain.add(s);
    }
    return chain.reversed.toList();
  }
}
