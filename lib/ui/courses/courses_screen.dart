import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../domain/academic_snapshot.dart';
import '../../domain/course_style.dart';
import '../../providers.dart';
import '../common.dart';
import '../theme/app_theme.dart';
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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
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
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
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
    final p = Brand.of(context);
    final text = theme.textTheme;
    Widget stat(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(value, style: text.titleMedium?.copyWith(color: p.onHero)),
        Text(label, style: text.bodySmall?.copyWith(color: p.onHeroMuted)),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: p.hero,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 4, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$state · $dates',
                    style: text.bodySmall?.copyWith(color: p.onHeroMuted),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fmtGrade(view.average),
                              style: w(text.displaySmall, 700).copyWith(
                                color: p.onHero,
                                letterSpacing: -1.2,
                                height: 1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Promedio del ciclo',
                              style: text.bodySmall?.copyWith(
                                color: p.onHeroMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      stat('${view.courses.length}', 'cursos'),
                      const SizedBox(width: 18),
                      stat('${view.credits}', 'créditos'),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              iconColor: Brand.of(context).onHero,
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
      destructive: false,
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
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;
    final c = course.course;
    final color = courseColor(c.colorIndex);
    final grade = course.displayGrade;
    final subtitle = [
      if (c.teacher.isNotEmpty) c.teacher,
      '${c.credits} créditos',
    ].join(' · ');
    final inProgress = c.status == CourseStatus.enCurso && course.hasFormula;
    final evaluated = course.grades.evaluatedWeight;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CourseDetailScreen(courseId: c.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(courseIcon(c.iconKey), color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      style: text.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      inProgress || c.status == CourseStatus.enCurso
                          ? subtitle
                          : '${c.status.label} · ${c.credits} créditos',
                      style: text.bodySmall?.copyWith(color: muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (inProgress) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: evaluated / 100,
                                minHeight: 5,
                                color: color,
                                backgroundColor: color.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${evaluated.round()}%',
                            style: text.labelSmall?.copyWith(color: muted),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Text(
                fmtGrade(grade),
                style: w(text.headlineSmall, 700).copyWith(
                  color: gradeColor(context, grade, course.rules),
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
