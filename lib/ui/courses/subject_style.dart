import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/academic_snapshot.dart';
import '../../domain/curriculum.dart';

/// Cómo se ve un intento de un curso en la malla.
enum AttemptLook {
  aprobado('Aprobado', Icons.check_circle),
  enCurso('En curso', Icons.timelapse),
  desaprobado('Desaprobado', Icons.cancel_outlined),
  retirado('Retirado', Icons.remove_circle_outline),
  disponible('Puedes llevarlo', Icons.lock_open),
  bloqueado('Con requisitos pendientes', Icons.lock_outline);

  const AttemptLook(this.label, this.icon);
  final String label;
  final IconData icon;

  static AttemptLook of(CourseView attempt, Subject subject) =>
      switch (attempt.course.status) {
        CourseStatus.aprobado => aprobado,
        CourseStatus.enCurso => enCurso,
        CourseStatus.desaprobado => desaprobado,
        CourseStatus.retirado => retirado,
        CourseStatus.pendiente =>
          subject.state == SubjectState.bloqueado ? bloqueado : disponible,
      };

  Color background(ColorScheme c) => switch (this) {
    aprobado => c.primaryContainer,
    enCurso => c.tertiaryContainer,
    desaprobado => c.errorContainer,
    retirado || bloqueado => c.surfaceContainerHighest,
    disponible => c.surfaceContainerLow,
  };

  Color foreground(ColorScheme c) => switch (this) {
    aprobado => c.onPrimaryContainer,
    enCurso => c.onTertiaryContainer,
    desaprobado => c.onErrorContainer,
    retirado || bloqueado => c.onSurfaceVariant,
    disponible => c.onSurface,
  };

  /// Color del ícono en listas sobre la superficie normal.
  Color accent(ColorScheme c) => switch (this) {
    aprobado => c.primary,
    enCurso => c.tertiary,
    desaprobado => c.error,
    retirado || bloqueado => c.outline,
    disponible => c.primary,
  };
}

/// "1.ª vez", "2.ª vez"…
String attemptLabel(int n) => '$n.ª vez';

/// Lo que le falta a un curso para poder llevarse, en una línea.
String missingText(Subject s) {
  final parts = [
    for (final r in s.missing)
      switch (r.state) {
        SubjectState.enCurso => '${r.name} (en curso)',
        SubjectState.porRepetir => '${r.name} (por volver a llevar)',
        _ => r.name,
      },
    if (s.creditsMissing > 0)
      '${s.creditsMissing} créditos más (pide ${s.minCredits})',
  ];
  return parts.isEmpty ? '' : 'Falta aprobar: ${parts.join(', ')}';
}

/// Subtítulo de un intento en las listas de la malla.
String attemptSubtitle(CourseView attempt, Subject subject) {
  final look = AttemptLook.of(attempt, subject);
  final n = subject.attemptNumber(attempt.course.id);
  return [
    look == AttemptLook.bloqueado ? missingText(subject) : look.label,
    '${attempt.course.credits} cr',
    if (subject.attempts.length > 1) attemptLabel(n),
  ].join(' · ');
}
