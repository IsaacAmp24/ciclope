import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/academic_snapshot.dart';
import '../../domain/curriculum.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
import 'course_detail_screen.dart';
import 'history_screen.dart';
import 'subject_style.dart';

void openCourse(BuildContext context, int courseId) => Navigator.of(context)
    .push(
      MaterialPageRoute<void>(
        builder: (_) => CourseDetailScreen(courseId: courseId),
      ),
    );

/// Malla curricular: todos los ciclos, qué se puede llevar y qué falta.
class CurriculumScreen extends ConsumerStatefulWidget {
  const CurriculumScreen({super.key});

  @override
  ConsumerState<CurriculumScreen> createState() => _CurriculumScreenState();
}

class _CurriculumScreenState extends ConsumerState<CurriculumScreen> {
  bool _map = false;
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final cur = ref.watch(curriculumProvider).value;
    if (cur == null) return const Scaffold();
    final s = cur.snapshot;
    final theme = Theme.of(context);
    final creditsInCourse = s.allCourses
        .where((c) => c.course.status == CourseStatus.enCurso)
        .fold(0, (sum, c) => sum + c.course.credits);
    final pendingCredits = (s.totalCredits - s.approvedCredits).clamp(
      0,
      100000,
    );
    Subject? selected;
    for (final x in cur.subjects) {
      if (x.id == _selected) selected = x;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Malla curricular'),
        actions: [
          IconButton(
            tooltip: 'Historial académico',
            icon: const Icon(Icons.history_edu_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _map && selected != null
          ? _SelectionPanel(
              subject: selected,
              curriculum: cur,
              onClose: () => setState(() => _selected = null),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          MetricRow(
            children: [
              MetricTile(
                label: 'Créditos aprobados',
                value: '${s.approvedCredits}',
              ),
              MetricTile(label: 'En curso', value: '$creditsInCourse'),
              MetricTile(label: 'Por aprobar', value: '$pendingCredits'),
            ],
          ),
          const SizedBox(height: 12),
          _Outlook(curriculum: cur),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.view_list_outlined),
                label: Text('Por ciclos'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.grid_view_outlined),
                label: Text('Mapa'),
              ),
            ],
            selected: {_map},
            onSelectionChanged: (v) => setState(() {
              _map = v.first;
              _selected = null;
            }),
          ),
          if (_map) ...[
            const SizedBox(height: 8),
            Text(
              'Toca un curso para ver qué necesita y qué abre. '
              'Mantén presionado para abrirlo.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            _CurriculumMap(
              curriculum: cur,
              selected: selected,
              onSelect: (x) =>
                  setState(() => _selected = x.id == _selected ? null : x.id),
            ),
            const SizedBox(height: 12),
            const _MapLegend(),
          ] else
            for (final cv in s.cycles) _CycleCard(cycle: cv, curriculum: cur),
        ],
      ),
    );
  }
}

/// Lo que se puede llevar, lo que hay que repetir y la cadena más larga.
class _Outlook extends StatelessWidget {
  const _Outlook({required this.curriculum});
  final Curriculum curriculum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cur = curriculum;
    final available = cur.withState(SubjectState.disponible);
    final retake = cur.withState(SubjectState.porRepetir);
    final misplaced = cur.subjects.where((x) => x.isMisplaced).toList();
    final chain = cur.longestPendingChain();
    final hasRequirements = cur.subjects.any(
      (x) => x.requires.isNotEmpty || x.minCredits > 0,
    );
    final ahead = cur.snapshot.cycles.where((c) => !c.cycle.isClosed).length;
    final hasCurrent = cur.snapshot.currentCycle != null;
    final startsNow =
        chain.isNotEmpty && chain.first.state == SubjectState.enCurso;
    // Si la cadena no empieza en el ciclo actual, empieza en el siguiente.
    final needed = chain.length + (startsNow || !hasCurrent ? 0 : 1);

    Widget chips(List<Subject> list, AttemptLook look) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final x in list)
          ActionChip(
            avatar: Icon(
              look.icon,
              size: 18,
              color: look.accent(theme.colorScheme),
            ),
            label: Text(x.name),
            onPressed: () => openCourse(context, x.latest.course.id),
          ),
      ],
    );

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(text, style: theme.textTheme.titleSmall),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!hasRequirements) ...[
              label('Requisitos'),
              Text(
                'Abre un curso y, en "Malla", marca qué cursos pide antes. '
                'Así verás aquí qué puedes llevar cada ciclo y cuánto te falta '
                'como mínimo para terminar.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (available.isNotEmpty) ...[
              label('Puedes llevar (${available.length})'),
              chips(available, AttemptLook.disponible),
            ],
            if (retake.isNotEmpty) ...[
              label('Por volver a llevar (${retake.length})'),
              chips(retake, AttemptLook.desaprobado),
            ],
            if (chain.length >= 2) ...[
              label('Lo mínimo que te falta'),
              Text(
                chain.map((x) => x.name).join(' → '),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Cada curso pide el anterior, así que te quedan al menos '
                '$needed ciclos${hasCurrent ? ', contando el actual' : ''}.'
                '${needed > ahead ? ' Tu malla tiene $ahead por delante: agrega ciclos o revisa los requisitos.' : ''}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: needed > ahead
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            for (final x in misplaced)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InkWell(
                  onTap: () => openCourse(context, x.latest.course.id),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${x.name} está en el ${x.cycle?.cycle.name ?? 'ciclo'}, '
                          'pero pide ${x.missing.where((r) => r.cycleNumber >= x.cycleNumber).map((r) => r.name).join(' y ')}, '
                          'que va en el mismo ciclo o después.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (hasRequirements &&
                available.isEmpty &&
                retake.isEmpty &&
                chain.length < 2 &&
                misplaced.isEmpty) ...[
              label('Todo en orden'),
              Text(
                'No hay cursos pendientes que puedas llevar todavía.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CycleCard extends StatelessWidget {
  const _CycleCard({required this.cycle, required this.curriculum});
  final CycleView cycle;
  final Curriculum curriculum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cv = cycle;
    final rules = curriculum.snapshot.rules;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: cv.cycle.isCurrent,
        shape: const Border(),
        title: Text(cv.cycle.name, style: w(theme.textTheme.bodyLarge, 700)),
        subtitle: Text(
          '${cv.courses.length} cursos · ${cv.credits} cr'
          '${cv.average == null ? '' : ' · promedio ${fmtGrade(cv.average)}'}',
        ),
        leading: Icon(
          cv.cycle.isClosed
              ? Icons.check_circle
              : cv.cycle.isCurrent
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          color: cv.cycle.isClosed || cv.cycle.isCurrent
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
        ),
        children: [
          if (cv.courses.isEmpty)
            const ListTile(dense: true, title: Text('Sin cursos registrados')),
          for (final c in cv.courses)
            if (curriculum.subjectOf(c.course.id) case final subject?)
              ListTile(
                dense: true,
                leading: Icon(
                  AttemptLook.of(c, subject).icon,
                  color: AttemptLook.of(c, subject).accent(theme.colorScheme),
                ),
                title: Text(c.course.name),
                subtitle: Text(attemptSubtitle(c, subject)),
                trailing: c.displayGrade == null
                    ? null
                    : Text(
                        fmtGrade(c.displayGrade),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: gradeColor(context, c.displayGrade, rules),
                        ),
                      ),
                onTap: () => openCourse(context, c.course.id),
              ),
        ],
      ),
    );
  }
}

/// Los ciclos como columnas, como la malla impresa de la universidad.
class _CurriculumMap extends StatelessWidget {
  const _CurriculumMap({
    required this.curriculum,
    required this.selected,
    required this.onSelect,
  });

  final Curriculum curriculum;
  final Subject? selected;
  final ValueChanged<Subject> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sel = selected;
    final requirements = sel == null
        ? const <Subject>{}
        : curriculum.allRequirements(sel);
    final unlocks = sel == null
        ? const <Subject>{}
        : curriculum.allUnlocks(sel);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          for (final cv in curriculum.snapshot.cycles)
            SizedBox(
              width: 140,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cv.cycle.name,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: cv.cycle.isCurrent
                                ? theme.colorScheme.primary
                                : null,
                          ),
                        ),
                        Text(
                          cv.cycle.isCurrent
                              ? 'Actual · ${cv.credits} cr'
                              : '${cv.credits} cr',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final c in cv.courses)
                    if (curriculum.subjectOf(c.course.id) case final subject?)
                      _MapTile(
                        attempt: c,
                        subject: subject,
                        role: sel == null
                            ? _Role.none
                            : subject == sel
                            ? _Role.selected
                            : requirements.contains(subject)
                            ? _Role.requirement
                            : unlocks.contains(subject)
                            ? _Role.unlock
                            : _Role.dimmed,
                        onTap: () => onSelect(subject),
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

enum _Role { none, selected, requirement, unlock, dimmed }

class _MapTile extends StatelessWidget {
  const _MapTile({
    required this.attempt,
    required this.subject,
    required this.role,
    required this.onTap,
  });

  final CourseView attempt;
  final Subject subject;
  final _Role role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final look = AttemptLook.of(attempt, subject);
    final fg = look.foreground(scheme);
    final border = switch (role) {
      _Role.selected => BorderSide(color: scheme.onSurface, width: 2),
      _Role.requirement => BorderSide(color: scheme.primary, width: 2),
      _Role.unlock => BorderSide(color: scheme.tertiary, width: 2),
      _ when look == AttemptLook.disponible => BorderSide(
        color: scheme.primary,
      ),
      _ => BorderSide.none,
    };
    final tag = switch (role) {
      _Role.requirement => 'Lo necesita',
      _Role.unlock => 'Lo abre',
      _ => null,
    };
    final grade = attempt.displayGrade;
    final n = subject.attemptNumber(attempt.course.id);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: role == _Role.dimmed ? 0.35 : 1,
      child: Material(
        color: look.background(scheme),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: border,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: () => openCourse(context, attempt.course.id),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tag != null)
                  Text(
                    tag,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: role == _Role.requirement
                          ? scheme.primary
                          : scheme.tertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1, right: 4),
                      child: Icon(look.icon, size: 14, color: fg),
                    ),
                    Expanded(
                      child: Text(
                        attempt.course.name,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: fg,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${attempt.course.credits} cr',
                    if (grade != null) fmtGrade(grade),
                    if (subject.attempts.length > 1) attemptLabel(n),
                  ].join(' · '),
                  style: theme.textTheme.labelSmall?.copyWith(color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final look in AttemptLook.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: look.background(scheme),
                  borderRadius: BorderRadius.circular(4),
                  border: look == AttemptLook.disponible
                      ? Border.all(color: scheme.primary)
                      : null,
                ),
                child: Icon(
                  look.icon,
                  size: 12,
                  color: look.foreground(scheme),
                ),
              ),
              const SizedBox(width: 4),
              Text(look.label, style: theme.textTheme.labelSmall),
            ],
          ),
      ],
    );
  }
}

/// Abajo, con el curso tocado en el mapa.
class _SelectionPanel extends StatelessWidget {
  const _SelectionPanel({
    required this.subject,
    required this.curriculum,
    required this.onClose,
  });

  final Subject subject;
  final Curriculum curriculum;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final x = subject;
    final look = AttemptLook.of(x.latest, x);
    final after = curriculum.allUnlocks(x);
    final asks = [
      for (final r in x.requires) r.name,
      if (x.minCredits > 0) '${x.minCredits} créditos aprobados',
    ];
    return Material(
      elevation: 3,
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    look.icon,
                    size: 20,
                    color: look.accent(theme.colorScheme),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      x.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: onClose,
                  ),
                ],
              ),
              Text(
                look == AttemptLook.bloqueado ? missingText(x) : look.label,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                asks.isEmpty
                    ? 'No pide ningún curso antes.'
                    : 'Pide: ${asks.join(', ')}',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                after.isEmpty
                    ? 'No es requisito de otro curso.'
                    : 'Abre: ${x.unlocks.map((u) => u.name).join(', ')}'
                          '${after.length > x.unlocks.length ? ' y ${after.length - x.unlocks.length} más después' : ''}',
                style: theme.textTheme.bodySmall,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => openCourse(context, x.latest.course.id),
                  child: const Text('Ver curso'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
