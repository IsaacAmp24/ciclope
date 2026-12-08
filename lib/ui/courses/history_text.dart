import 'package:intl/intl.dart';

import '../../data/database.dart';
import '../../domain/history.dart';
import '../common.dart';
import 'subject_style.dart';

/// El historial en texto, para compartir por WhatsApp o correo.
String historyText(AcademicHistory h) {
  final s = h.snapshot;
  final career = s.career;
  final month = DateFormat('MMM yyyy', 'es');
  final out = StringBuffer();
  out.writeln(
    'Historial académico${career == null || career.studentName.isEmpty ? '' : ' de ${career.studentName}'}',
  );
  if (career != null) {
    out.writeln(
      [
        career.careerName,
        if (career.university.isNotEmpty) career.university,
      ].join(' · '),
    );
  }
  out.writeln(
    'Promedio acumulado: ${fmtGrade(s.careerAverage)} · '
    '${s.approvedCredits} de ${s.totalCredits} créditos aprobados',
  );

  for (final r in h.records) {
    final cy = r.cycle;
    out.writeln();
    final dates = cy.startDate == null
        ? ''
        : ' · ${month.format(cy.startDate!)}'
              '${cy.endDate == null ? '' : ' – ${month.format(cy.endDate!)}'}';
    out.writeln('${cy.name}${r.isCurrent ? ' (en curso)' : ''}$dates');
    out.writeln(
      [
        'Promedio ${fmtGrade(r.average)}${r.isCurrent ? ' parcial' : ''}',
        if (!r.isCurrent) 'acumulado ${fmtGrade(r.cumulative)}',
        r.isCurrent
            ? '${r.creditsTaken} cr matriculados'
            : '${r.creditsApproved} de ${r.creditsTaken} cr aprobados',
      ].join(' · '),
    );
    for (final c in r.view.courses) {
      final subject = h.curriculum.subjectOf(c.course.id);
      final n = subject?.attemptNumber(c.course.id) ?? 1;
      final grade = c.course.status == CourseStatus.enCurso
          ? (c.displayGrade == null
                ? null
                : '${fmtGrade(c.displayGrade)} parcial')
          : (c.finalGrade == null ? null : fmtGrade(c.finalGrade));
      out.writeln(
        '- ${c.course.name} (${c.course.credits} cr): '
        '${[?grade, c.course.status.label.toLowerCase()].join(', ')}'
        '${(subject?.attempts.length ?? 1) > 1 ? ' (${attemptLabel(n)})' : ''}',
      );
    }
  }
  return out.toString().trimRight();
}
