import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/academic_snapshot.dart';
import '../../domain/course_style.dart';
import '../../providers.dart';
import '../common.dart';
import 'course_detail_screen.dart';
import 'course_form_screen.dart';
import 'curriculum_screen.dart';
import 'cycle_form_screen.dart';

class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key});

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  int? _selectedCycleId;
  final _selectedChipKey = GlobalKey();
  bool _scrolledToSelected = false;

  /// La primera vez, desplaza la barra de ciclos hasta el seleccionado
  /// (normalmente el actual, que puede quedar fuera de la pantalla).
  void _scrollToSelectedOnce() {
    if (_scrolledToSelected) return;
    _scrolledToSelected = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _selectedChipKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(snapshotProvider).value;
    if (s == null) return const SizedBox.shrink();

    final cycles = s.cycles;
    CycleView? selected;
    for (final c in cycles) {
      if (c.cycle.id == _selectedCycleId) selected = c;
    }
    selected ??= s.currentCycle ?? (cycles.isEmpty ? null : cycles.first);
    if (selected != null) _scrollToSelectedOnce();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cursos'),
        actions: [
          IconButton(
            tooltip: 'Malla curricular',
            icon: const Icon(Icons.account_tree_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CurriculumScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Agregar ciclo',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CycleFormScreen(
                  careerId: s.career!.id,
                  nextNumber: cycles.isEmpty ? 1 : cycles.last.cycle.number + 1,
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: selected == null
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Curso'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CourseFormScreen(
                    cycleId: selected!.cycle.id,
                    suggestedColor: selected.courses.length,
                    defaultStatus: selected.cycle.isCurrent
                        ? CourseStatus.enCurso
                        : selected.cycle.isClosed
                        ? CourseStatus.aprobado
                        : CourseStatus.pendiente,
                  ),
                ),
              ),
            ),
      body: cycles.isEmpty
          ? const EmptyState(
              icon: Icons.layers_outlined,
              title: 'Agrega tu primer ciclo',
              message: 'Usa el botón de arriba para crear un ciclo y luego sus cursos.',
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final c in cycles)
                        ChoiceChip(
                          key: c.cycle.id == selected!.cycle.id
                              ? _selectedChipKey
                              : null,
                          label: Text(
                            c.cycle.isCurrent
                                ? '${c.cycle.name} · actual'
                                : c.cycle.name,
                          ),
                          selected: c.cycle.id == selected.cycle.id,
                          onSelected: (_) =>
                              setState(() => _selectedCycleId = c.cycle.id),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _CycleHeader(view: selected!, snapshot: s),
                ),
                if (selected.courses.isEmpty)
                  const EmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'Sin cursos en este ciclo',
                    message: 'Agrega los cursos con el botón "Curso".',
                  )
                else
                  for (final c in selected.courses)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: CourseCard(course: c),
                    ),
              ],
            ),
    );
  }
}

class _CycleHeader extends ConsumerWidget {
  const _CycleHeader({required this.view, required this.snapshot});
  final CycleView view;
  final AcademicSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cycle = view.cycle;
    final db = ref.read(databaseProvider);
    final dates = cycle.startDate == null
        ? 'Sin fechas'
        : '${fmtShortDate(cycle.startDate)} – ${fmtShortDate(cycle.endDate)}';
    final state = cycle.isClosed
        ? 'Cerrado'
        : cycle.isCurrent
        ? 'En curso'
        : 'Por venir';
    return Card.filled(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$state · $dates', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    '${view.courses.length} cursos · ${view.credits} créditos'
                    ' · promedio ${fmtGrade(view.average)}',
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (action) async {
                switch (action) {
                  case 'edit':
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CycleFormScreen(
                          careerId: cycle.careerId,
                          nextNumber: cycle.number,
                          existing: cycle,
                        ),
                      ),
                    );
                  case 'current':
                    await db.setCurrentCycle(cycle.id);
                  case 'close':
                    await _closeCycle(context, db);
                  case 'reopen':
                    await db.saveCycle(
                      CyclesCompanion(
                        id: Value(cycle.id),
                        isClosed: const Value(false),
                      ),
                    );
                  case 'delete':
                    final ok = await confirm(
                      context,
                      title: '¿Eliminar ${cycle.name}?',
                      message:
                          'Se eliminarán sus ${view.courses.length} cursos y todas sus notas.',
                    );
                    if (ok) await db.deleteCycle(cycle.id);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Editar ciclo y fechas'),
                ),
                if (!cycle.isCurrent)
                  const PopupMenuItem(
                    value: 'current',
                    child: Text('Marcar como ciclo actual'),
                  ),
                if (!cycle.isClosed)
                  const PopupMenuItem(
                    value: 'close',
                    child: Text('Cerrar ciclo'),
                  )
                else
                  const PopupMenuItem(
                    value: 'reopen',
                    child: Text('Reabrir ciclo'),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Eliminar ciclo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Cierra el ciclo: cada curso en curso pasa a aprobado o desaprobado
  /// según su nota final, y nada se borra.
  Future<void> _closeCycle(BuildContext context, AppDatabase db) async {
    final open = view.courses
        .where((c) => c.course.status == CourseStatus.enCurso)
        .toList();
    final withoutGrade = open.where((c) => c.finalGrade == null).length;
    final ok = await confirm(
      context,
      title: '¿Cerrar ${view.cycle.name}?',
      message: [
        'Los cursos en curso quedarán como aprobados o desaprobados según su nota final. '
            'Tus notas y datos se conservan.',
        if (withoutGrade > 0)
          '$withoutGrade curso(s) todavía tienen notas pendientes; se quedarán "en curso" hasta que las completes.',
      ].join('\n\n'),
      action: 'Cerrar ciclo',
    );
    if (!ok) return;
    final rules = snapshot.rules;
    await db.transaction(() async {
      for (final c in open) {
        final f = c.finalGrade;
        if (f == null) continue;
        await db.saveCourse(
          CoursesCompanion(
            id: Value(c.course.id),
            status: Value(
              rules.passes(f)
                  ? CourseStatus.aprobado
                  : CourseStatus.desaprobado,
            ),
          ),
        );
      }
      await db.saveCycle(
        CyclesCompanion(
          id: Value(view.cycle.id),
          isClosed: const Value(true),
          isCurrent: const Value(false),
        ),
      );
      // El siguiente ciclo pasa a ser el actual, si existe.
      for (final next in snapshot.cycles) {
        if (next.cycle.number > view.cycle.number && !next.cycle.isClosed) {
          await db.setCurrentCycle(next.cycle.id);
          break;
        }
      }
    });
  }
}

class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.course});
  final CourseView course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = course.course;
    final color = courseColor(c.colorIndex);
    final grade = course.displayGrade;
    final subtitle = [
      if (c.teacher.isNotEmpty) c.teacher,
      if (c.room.isNotEmpty) c.room,
      '${c.credits} cr',
    ].join(' · ');
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CourseDetailScreen(courseId: c.id),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.15),
                        foregroundColor: color,
                        child: Icon(courseIcon(c.iconKey), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name, style: theme.textTheme.titleSmall),
                            Text(subtitle, style: theme.textTheme.bodySmall),
                            if (c.status == CourseStatus.enCurso &&
                                course.hasFormula) ...[
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: course.grades.evaluatedWeight / 100,
                                  minHeight: 4,
                                  color: color,
                                  backgroundColor: color.withValues(
                                    alpha: 0.15,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${course.grades.evaluatedWeight.round()}% evaluado',
                                style: theme.textTheme.labelSmall,
                              ),
                            ] else if (c.status != CourseStatus.enCurso)
                              Text(
                                c.status.label,
                                style: theme.textTheme.labelSmall,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        fmtGrade(grade),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: gradeColor(context, grade, course.rules),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
