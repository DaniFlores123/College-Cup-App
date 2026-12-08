import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/csv.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';
import '../../widgets/study_summary.dart';

class ResultsScreen extends StatefulWidget {
  final String? initialQuizId;
  const ResultsScreen({super.key, this.initialQuizId});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  List<CategoryItem> _cats = [];
  List<Quiz> _quizzes = [];
  List<QuizResult> _results = [];
  List<Profile> _students = [];
  String? _categoryId;
  String? _quizId;
  String _search = '';
  bool _sortAsc = false;
  int _sortCol = 3;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _quizId = widget.initialQuizId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([
        Api.categories(),
        Api.quizzes().catchError((_) => <Quiz>[]), // coach puede no tener acceso
        Api.results(),
        Api.students().catchError((_) => <Profile>[]),
      ]);
      _cats = r[0] as List<CategoryItem>;
      _quizzes = r[1] as List<Quiz>;
      _results = r[2] as List<QuizResult>;
      _students = r[3] as List<Profile>;
      if (_quizId != null) {
        _categoryId =
            _quizzes.where((q) => q.id == _quizId).firstOrNull?.categoryId;
      }
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  String? get _categoryName =>
      _cats.where((c) => c.id == _categoryId).firstOrNull?.name;

  Quiz? get _selectedQuiz => _quizId == null
      ? null
      : _quizzes.where((q) => q.id == _quizId).firstOrNull;

  /// Alumnos de la categoría de la evaluación elegida que aún no la realizan.
  List<Profile> get _pending {
    final quiz = _selectedQuiz;
    if (quiz == null) return const [];
    final done = _results
        .where((r) => r.quizId == quiz.id)
        .map((r) => r.studentId)
        .toSet();
    final s = _search.toLowerCase();
    return _students
        .where((p) =>
            p.categoryId == quiz.categoryId &&
            !done.contains(p.id) &&
            (s.isEmpty ||
                p.name.toLowerCase().contains(s) ||
                p.email.toLowerCase().contains(s)))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  List<QuizResult> get _filtered {
    final list = _results.where((r) {
      if (_categoryId != null && r.category != _categoryName) return false;
      if (_quizId != null && r.quizId != _quizId) return false;
      if (_search.isNotEmpty) {
        final s = _search.toLowerCase();
        if (!r.studentName.toLowerCase().contains(s) &&
            !r.studentEmail.toLowerCase().contains(s)) {
          return false;
        }
      }
      return true;
    }).toList();

    int cmp(QuizResult a, QuizResult b) => switch (_sortCol) {
          0 => a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase()),
          1 => (a.category ?? '').compareTo(b.category ?? ''),
          2 => (a.quizTitle ?? '').compareTo(b.quizTitle ?? ''),
          3 => a.percentage.compareTo(b.percentage),
          _ => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
        };
    list.sort((a, b) => _sortAsc ? cmp(a, b) : cmp(b, a));
    return list;
  }

  void _export(List<QuizResult> list) {
    final pending = _pending;
    if (list.isEmpty && pending.isEmpty) {
      showSnack(context, 'No hay resultados para exportar', error: true);
      return;
    }
    try {
      exportResultsCsv(list,
          pending: pending,
          quizTitle: _selectedQuiz?.title,
          name: 'resultados_${_categoryName ?? 'todas'}');
      showSnack(context, 'Archivo CSV descargado 📥');
    } catch (e) {
      showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'No se pudo cargar',
        message: _error,
        action:
            FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    final list = _filtered;
    final quizOptions = _quizzes
        .where((q) => _categoryId == null || q.categoryId == _categoryId)
        .toList();

    return ResponsiveBody(
      maxWidth: 1300,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Resultados',
            subtitle: 'Consulta por categoría o evaluación y exporta a Excel (CSV).',
            trailing: Wrap(spacing: 10, children: [
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Actualizar'),
              ),
              FilledButton.icon(
                onPressed: () => _export(list),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Exportar'),
              ),
            ]),
          ),

          // ------------------------------------------------ Filtros
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(spacing: 14, runSpacing: 14, children: [
                SizedBox(
                  width: context.isMobile ? double.infinity : 260,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('cat$_categoryId'),
                    initialValue: _categoryId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Categoría', isDense: true),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('Todas')),
                      for (final c in _cats)
                        DropdownMenuItem<String?>(
                            value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setState(() {
                      _categoryId = v;
                      _quizId = null;
                    }),
                  ),
                ),
                if (_quizzes.isNotEmpty)
                  SizedBox(
                    width: context.isMobile ? double.infinity : 300,
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('quiz$_categoryId$_quizId'),
                      initialValue: _quizId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Evaluación', isDense: true),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null, child: Text('Todas')),
                        for (final q in quizOptions)
                          DropdownMenuItem<String?>(
                              value: q.id,
                              child: Text(q.title,
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _quizId = v),
                    ),
                  ),
                SizedBox(
                  width: context.isMobile ? double.infinity : 280,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar alumno…',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),

          _StatsRow(
            results: list,
            pending: _selectedQuiz == null ? null : _pending.length,
          ),
          const SizedBox(height: 16),

          // Resumen grupal con IA (solo con una evaluación elegida)
          if (_selectedQuiz != null) ...[
            GroupSummaryCard(
              key: ValueKey('group-${_selectedQuiz!.id}'),
              quizId: _selectedQuiz!.id,
              currentCount:
                  _results.where((r) => r.quizId == _selectedQuiz!.id).length,
            ),
            const SizedBox(height: 16),
          ],

          if (_categoryId == null && _quizId == null && _results.isNotEmpty) ...[
            _CategorySummary(
              results: _results,
              categories: _cats,
              onTap: (id) => setState(() => _categoryId = id),
            ),
            const SizedBox(height: 16),
          ],

          if (list.isEmpty)
            EmptyState(
              icon: Icons.insights_outlined,
              title: 'Sin resultados',
              message: _selectedQuiz != null
                  ? 'Ningún alumno ha realizado esta evaluación todavía.'
                  : 'No hay evaluaciones realizadas con estos filtros.',
            )
          else if (context.width >= 900)
            Card(
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: c.maxWidth),
                child: DataTable(
                  dataRowMinHeight: 56,
                  dataRowMaxHeight: 68,
                  sortColumnIndex: _sortCol,
                  sortAscending: _sortAsc,
                  showCheckboxColumn: false,
                  headingRowColor: WidgetStatePropertyAll(
                      CCColors.primary.withValues(alpha: 0.06)),
                  columns: [
                    for (final (i, label) in const [
                      'Alumno',
                      'Categoría',
                      'Evaluación',
                      'Nota',
                      'Fecha'
                    ].indexed)
                      DataColumn(
                        label: Text(label,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        numeric: i == 3,
                        onSort: (_, asc) => setState(() {
                          _sortCol = i;
                          _sortAsc = asc;
                        }),
                      ),
                  ],
                  rows: [
                    for (final r in list)
                      DataRow(
                        onSelectChanged: (_) =>
                            context.go('/admin/results/${r.id}'),
                        cells: [
                          DataCell(Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.studentName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(r.studentEmail,
                                  style: const TextStyle(
                                      fontSize: 12, color: CCColors.muted)),
                            ],
                          )),
                          DataCell(Text(r.category ?? '—')),
                          DataCell(Text(r.quizTitle ?? '—')),
                          DataCell(Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${r.score}/${r.total}  ',
                                  style:
                                      const TextStyle(color: CCColors.muted)),
                              StatusChip(
                                  label: fmtPct(r.percentage),
                                  color: levelColor(r.percentage)),
                            ],
                          )),
                          DataCell(Text(fmtDateTime(r.createdAt))),
                        ],
                      ),
                  ],
                ),
                ),
                ),
              ),
            )
          else
            Card(
              child: Column(children: [
                for (final r in list) ...[
                  ListTile(
                    onTap: () => context.go('/admin/results/${r.id}'),
                    leading: ScoreRing(percentage: r.percentage, size: 44),
                    title: Text(r.studentName,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${r.category ?? ''} · ${r.score}/${r.total} pts\n${fmtDateTime(r.createdAt)}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                  if (r != list.last) const Divider(height: 1),
                ],
              ]),
            ),

          // Alumnos que NO han realizado la evaluación elegida
          if (_selectedQuiz != null) ...[
            const SizedBox(height: 28),
            _PendingSection(quiz: _selectedQuiz!, students: _pending),
          ],
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final List<QuizResult> results;

  /// Alumnos sin realizar (solo cuando hay una evaluación elegida).
  final int? pending;
  const _StatsRow({required this.results, this.pending});

  @override
  Widget build(BuildContext context) {
    final n = results.length;
    final avg = n == 0
        ? 0.0
        : results.map((r) => r.percentage).reduce((a, b) => a + b) / n;
    final max = n == 0
        ? 0.0
        : results.map((r) => r.percentage).reduce((a, b) => a > b ? a : b);
    final passed = results.where((r) => r.percentage >= 60).length;

    Widget stat(String label, String value, Color color, IconData icon) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800)),
                    Text(label,
                        style: const TextStyle(
                            color: CCColors.muted, fontSize: 12)),
                  ],
                ),
              ),
            ]),
          ),
        );

    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth < 600 ? 2 : 4;
      final w = (c.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (final s in [
          stat('Evaluados', pending == null ? '$n' : '$n de ${n + pending!}',
              CCColors.primary, Icons.groups_rounded),
          stat('Promedio', fmtPct(avg), levelColor(avg), Icons.speed_rounded),
          stat('Nota más alta', fmtPct(max), CCColors.success,
              Icons.emoji_events_rounded),
          stat(
              'Aprobados (≥60%)',
              n == 0 ? '0' : '$passed (${(passed * 100 / n).round()}%)',
              CCColors.warning,
              Icons.verified_rounded),
        ])
          SizedBox(width: w, child: s),
      ]);
    });
  }
}

class _CategorySummary extends StatelessWidget {
  final List<QuizResult> results;
  final List<CategoryItem> categories;
  final ValueChanged<String> onTap;

  const _CategorySummary({
    required this.results,
    required this.categories,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <({CategoryItem cat, int n, double avg})>[];
    for (final c in categories) {
      final rs = results.where((r) => r.category == c.name).toList();
      if (rs.isEmpty) continue;
      final avg =
          rs.map((r) => r.percentage).reduce((a, b) => a + b) / rs.length;
      rows.add((cat: c, n: rs.length, avg: avg));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Promedio por categoría',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: CCColors.primary)),
            const SizedBox(height: 12),
            for (final r in rows)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onTap(r.cat.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    SizedBox(
                      width: context.isMobile ? 90 : 160,
                      child: Text(r.cat.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: r.avg / 100,
                          minHeight: 12,
                          backgroundColor: CCColors.background,
                          valueColor: AlwaysStoppedAnimation(levelColor(r.avg)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 110,
                      child: Text('${fmtPct(r.avg)} · ${r.n} alum.',
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: CCColors.muted)),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PendingSection extends StatelessWidget {
  final Quiz quiz;
  final List<Profile> students;
  const _PendingSection({required this.quiz, required this.students});

  @override
  Widget build(BuildContext context) {
    final closed = quiz.isClosed;
    final label = closed ? 'No realizó' : 'Pendiente';
    final color = closed ? CCColors.danger : CCColors.warning;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Icon(Icons.hourglass_top_rounded, color: color),
          const SizedBox(width: 8),
          Text('Sin realizar (${students.length})',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        Text(
          closed
              ? 'La evaluación ya cerró y estos alumnos de ${quiz.categoryName ?? 'la categoría'} no la realizaron.'
              : 'Alumnos de ${quiz.categoryName ?? 'la categoría'} que aún no han realizado esta evaluación. Cierra el ${fmtDateTime(quiz.closesAt)}.',
          style: const TextStyle(color: CCColors.muted),
        ),
        const SizedBox(height: 12),
        if (students.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Row(children: [
                Icon(Icons.check_circle_rounded, color: CCColors.success),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                      'Todos los alumnos de la categoría ya realizaron esta evaluación 🎉'),
                ),
              ]),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (final s in students) ...[
                ListTile(
                  onTap: () => context.go('/admin/students/${s.id}'),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.12),
                    foregroundColor: color,
                    child: Text(s.initials,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  title: Text(s.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.email),
                  trailing: StatusChip(
                    label: label,
                    color: color,
                    icon: closed
                        ? Icons.cancel_rounded
                        : Icons.schedule_rounded,
                  ),
                ),
                if (s != students.last) const Divider(height: 1),
              ],
            ]),
          ),
      ],
    );
  }
}
