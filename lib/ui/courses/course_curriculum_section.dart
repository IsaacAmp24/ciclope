import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/curriculum.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
import 'curriculum_screen.dart' show openCourse;
import 'prerequisites_sheet.dart';
import 'subject_style.dart';

/// En el detalle del curso: estado en la malla, requisitos, lo que abre e
/// intentos anteriores.
class CourseCurriculumSection extends ConsumerWidget {
  const CourseCurriculumSection({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = ref.watch(curriculumProvider).value;
    final subject = cur?.subjectOf(course.id);
    if (cur == null || subject == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final db = ref.read(databaseProvider);
    final look = AttemptLook.of(subject.latest, subject);
    final after = cur.allUnlocks(subject);
    final candidates = cur.retakeCandidates(course.id);
    final isLatest = subject.latest.course.id == course.id;
    final approvedCredits = cur.snapshot.approvedCredits;

    Widget req(String text, bool ok, {VoidCallback? onTap}) => ActionChip(
      avatar: Icon(
        ok ? Icons.check_circle : Icons.lock_outline,
        size: 18,
        color: ok ? scheme.primary : scheme.outline,
      ),
      label: Text(text),
      onPressed: onTap,
    );

    final stateText = switch (subject.state) {
      SubjectState.bloqueado => missingText(subject),
      SubjectState.enCurso when after.isNotEmpty =>
        'Si lo apruebas se ${subject.unlocks.length == 1 ? 'abre' : 'abren'} '
            '${subject.unlocks.map((u) => u.name).join(', ')}.',
      SubjectState.porRepetir when after.isNotEmpty =>
        'Mientras no lo apruebes, ${after.length == 1 ? 'queda 1 curso' : 'quedan ${after.length} cursos'} en espera.',
      _ => null,
    };

    final label = w(
      theme.textTheme.labelMedium,
      600,
    ).copyWith(color: scheme.onSurfaceVariant);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Malla',
          trailing: TextButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Requisitos'),
            onPressed: () => showPrerequisitesSheet(context, subject),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconTile(icon: look.icon, color: look.accent(scheme)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(switch (subject.approvedAttempt) {
                        final a? when subject.attempts.length > 1 =>
                          'Aprobado en la ${attemptLabel(subject.attemptNumber(a.course.id))}',
                        _ => subject.state.label,
                      }, style: w(theme.textTheme.titleSmall, 700)),
                    ),
                  ],
                ),
                if (stateText != null) ...[
                  const SizedBox(height: 10),
                  Text(stateText, style: theme.textTheme.bodySmall),
                ],
                if (subject.state == SubjectState.porRepetir && isLatest) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.replay),
                    label: const Text('Volver a llevar'),
                    onPressed: () => _retake(context, ref, subject),
                  ),
                ],
                const SizedBox(height: 12),
                Text('Pide', style: label),
                const SizedBox(height: 4),
                if (subject.requires.isEmpty && subject.minCredits == 0)
                  Text(
                    'Ningún curso antes. Si el sílabo pide alguno, agrégalo en '
                    '"Requisitos".',
                    style: small,
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in subject.requires)
                        req(
                          r.name,
                          r.isApproved,
                          onTap: () => openCourse(context, r.latest.course.id),
                        ),
                      if (subject.minCredits > 0)
                        req(
                          '${subject.minCredits} créditos aprobados (tienes $approvedCredits)',
                          approvedCredits >= subject.minCredits,
                        ),
                    ],
                  ),
                if (subject.unlocks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Abre', style: label),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final u in subject.unlocks)
                        ActionChip(
                          avatar: Icon(
                            Icons.arrow_forward,
                            size: 18,
                            color: scheme.tertiary,
                          ),
                          label: Text(u.name),
                          onPressed: () =>
                              openCourse(context, u.latest.course.id),
                        ),
                    ],
                  ),
                  if (after.length > subject.unlocks.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Y después ${after.length - subject.unlocks.length == 1 ? 'otro curso más' : '${after.length - subject.unlocks.length} cursos más'}.',
                        style: small,
                      ),
                    ),
                ],
                if (subject.attempts.length > 1) ...[
                  const SizedBox(height: 12),
                  Text('Intentos', style: label),
                  for (final a in subject.attempts)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(
                        AttemptLook.of(a, subject).icon,
                        color: AttemptLook.of(a, subject).accent(scheme),
                      ),
                      title: Text(
                        '${attemptLabel(subject.attemptNumber(a.course.id))} · '
                        '${subject.cycleOf(a)?.cycle.name ?? ''}'
                        '${a.course.id == course.id ? ' (este)' : ''}',
                      ),
                      subtitle: Text(a.course.status.label),
                      trailing: Text(
                        fmtGrade(a.displayGrade),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: gradeColor(
                            context,
                            a.displayGrade,
                            cur.snapshot.rules,
                          ),
                        ),
                      ),
                      onTap: a.course.id == course.id
                          ? null
                          : () => openCourse(context, a.course.id),
                    ),
                  if (course.retakeOfId != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () async {
                          final ok = await confirm(
                            context,
                            title: '¿No es el mismo curso?',
                            message:
                                'Este intento queda como un curso aparte. Los '
                                'requisitos se quedan con el primer intento.',
                            action: 'Separar',
                            destructive: false,
                          );
                          if (ok) await db.linkRetake(course.id, null);
                        },
                        child: const Text('No es el mismo curso'),
                      ),
                    ),
                ],
                for (final c in candidates) ...[
                  const SizedBox(height: 12),
                  Card.filled(
                    margin: EdgeInsets.zero,
                    color: scheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '¿Es otra vez ${c.name} del '
                            '${c.cycle?.cycle.name ?? 'ciclo anterior'}?',
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            'Así cuenta como un solo curso: el que apruebes '
                            'cumple sus requisitos.',
                            style: small,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => db.linkRetake(course.id, c.id),
                              child: const Text('Sí, es el mismo'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _retake(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) async {
    final cur = ref.read(curriculumProvider).value!;
    final options = [
      for (final cv in cur.snapshot.cycles)
        if (!cv.cycle.isClosed && cv.cycle.number > subject.cycleNumber) cv,
    ];
    if (options.isEmpty) {
      snack(context, 'Primero crea el ciclo en el que lo vas a llevar.');
      return;
    }
    final cycle = await showDialog<Cycle>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('¿En qué ciclo llevas ${subject.name}?'),
        children: [
          for (final cv in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, cv.cycle),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  cv.cycle.isCurrent
                      ? '${cv.cycle.name} (actual)'
                      : cv.cycle.name,
                ),
              ),
            ),
        ],
      ),
    );
    if (cycle == null || !context.mounted) return;
    final id = await ref
        .read(databaseProvider)
        .retakeCourse(
          course,
          cycle.id,
          cycle.isCurrent ? CourseStatus.enCurso : CourseStatus.pendiente,
        );
    if (!context.mounted) return;
    snack(context, 'Agregado al ${cycle.name}, con la misma fórmula de notas.');
    openCourse(context, id);
  }
}
