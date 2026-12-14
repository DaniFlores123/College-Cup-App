import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';
import '../../widgets/question_scope.dart';

class QuizEditorScreen extends StatefulWidget {
  final String? quizId;
  const QuizEditorScreen({super.key, this.quizId});

  @override
  State<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

class _QuizEditorScreenState extends State<QuizEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();

  List<CategoryItem> _cats = [];
  List<QuestionGroup> _groups = [];
  List<Question> _bank = [];
  List<Quiz> _allQuizzes = [];
  String? _categoryId;
  DateTime _opensAt = DateTime.now();
  DateTime _closesAt = DateTime.now().add(const Duration(days: 7));
  bool _published = false;
  List<String> _selected = [];
  int _resultCount = 0;
  String _search = '';

  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.quizId == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Api.categories(),
        Api.questions(),
        Api.quizzes(),
        Api.questionGroups(),
      ]);
      _cats = r[0] as List<CategoryItem>;
      _bank = r[1] as List<Question>;
      _allQuizzes = r[2] as List<Quiz>;
      _groups = r[3] as List<QuestionGroup>;

      if (_isNew) {
        final now = DateTime.now();
        _opensAt = DateTime(now.year, now.month, now.day, 8);
        _closesAt = _opensAt.add(const Duration(days: 7, hours: 14));
        _categoryId = _cats.isEmpty ? null : _cats.first.id;
      } else {
        final row = await Api.quizRow(widget.quizId!);
        if (row == null) throw Exception('La evaluación no existe');
        final q = Quiz.fromMap(row);
        _title.text = q.title;
        _description.text = q.description ?? '';
        _categoryId = q.categoryId;
        _opensAt = q.opensAt;
        _closesAt = q.closesAt;
        _published = q.isPublished;
        _selected = await Api.quizQuestionIds(q.id);
        _resultCount = await Api.quizResultCount(q.id);
      }
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Question? _byId(String id) => _bank.where((q) => q.id == id).firstOrNull;

  CategoryItem? get _category => categoryById(_cats, _categoryId);

  /// Preguntas que puede usar la categoría: sus exclusivas + las de su grupo.
  List<Question> get _available => _bank.where((q) {
        if (!availableFor(q, _category)) return false;
        if (!q.isActive && !_selected.contains(q.id)) return false;
        if (_search.isNotEmpty &&
            !q.statement.toLowerCase().contains(_search.toLowerCase())) {
          return false;
        }
        return true;
      }).toList();

  int get _totalPoints =>
      _selected.map(_byId).whereType<Question>().fold(0, (a, q) => a + q.points);

  List<Quiz> get _overlapping => _allQuizzes.where((q) {
        if (q.id == widget.quizId) return false;
        if (q.categoryId != _categoryId || !q.isPublished) return false;
        return q.opensAt.isBefore(_closesAt) && q.closesAt.isAfter(_opensAt);
      }).toList();

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(DateTime(2020)) ? initial : DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return null;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_categoryId == null) {
      showSnack(context, 'Selecciona una categoría', error: true);
      return;
    }
    if (!_closesAt.isAfter(_opensAt)) {
      showSnack(context, 'La fecha de cierre debe ser posterior a la de apertura',
          error: true);
      return;
    }
    if (_published && _selected.isEmpty) {
      showSnack(context, 'Agrega al menos una pregunta antes de publicar',
          error: true);
      return;
    }
    if (_resultCount > 0) {
      final ok = await confirmDialog(context,
          title: 'Esta evaluación ya tiene $_resultCount resultado(s)',
          message:
              'Los resultados existentes no cambian, pero los alumnos que falten verán la nueva versión. ¿Continuar?',
          confirm: 'Guardar');
      if (!ok) return;
    }

    setState(() => _saving = true);
    try {
      await Api.saveQuiz(
        id: widget.quizId,
        categoryId: _categoryId!,
        title: _title.text,
        description: _description.text,
        opensAt: _opensAt,
        closesAt: _closesAt,
        isPublished: _published,
        questionIds: _selected,
      );
      if (!mounted) return;
      showSnack(context, 'Evaluación guardada ✅');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/admin/quizzes');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyState(
          icon: Icons.error_outline_rounded, title: 'Error', message: _error);
    }

    final wide = context.width >= 1100;
    final details = _details();
    final selected = _selectedPanel();
    final bank = _bankPanel();

    return ResponsiveBody(
      maxWidth: 1300,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go('/admin/quizzes'),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Evaluaciones'),
              ),
            ),
            PageHeader(
              title: _isNew ? 'Nueva evaluación' : 'Editar evaluación',
              subtitle:
                  'Elige la categoría, el periodo y las preguntas del banco.',
              trailing: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.save_rounded),
                label: const Text('Guardar evaluación'),
              ),
            ),
            if (_overlapping.isNotEmpty) ...[
              _Banner(
                color: CCColors.warning,
                icon: Icons.warning_amber_rounded,
                text:
                    'Ya hay otra evaluación publicada para esta categoría en ese periodo: '
                    '"${_overlapping.first.title}". Se recomienda una evaluación activa por categoría.',
              ),
              const SizedBox(height: 16),
            ],
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 380, child: details),
                  const SizedBox(width: 20),
                  Expanded(child: selected),
                  const SizedBox(width: 20),
                  Expanded(child: bank),
                ],
              )
            else ...[
              details,
              const SizedBox(height: 16),
              selected,
              const SizedBox(height: 16),
              bank,
            ],
          ],
        ),
      ),
    );
  }

  Widget _details() {
    Widget dateTile(String label, DateTime value, ValueChanged<DateTime> set) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final v = await _pickDateTime(value);
          if (v != null) setState(() => set(v));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.event_rounded),
          ),
          child: Text(fmtDateTime(value)),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _PanelTitle('Datos de la evaluación'),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Título'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Escribe un título' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Instrucciones (opcional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Categoría',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                for (final c in _cats)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) {
                if (v == _categoryId) return;
                setState(() {
                  _categoryId = v;
                  // Se conservan las preguntas que la nueva categoría también
                  // puede usar (ej. compartidas del mismo grupo)
                  final cat = categoryById(_cats, v);
                  _selected = _selected.where((id) {
                    final q = _byId(id);
                    return q != null && availableFor(q, cat);
                  }).toList();
                });
              },
            ),
            const SizedBox(height: 14),
            dateTile('Abre', _opensAt, (v) => _opensAt = v),
            const SizedBox(height: 14),
            dateTile('Cierra', _closesAt, (v) => _closesAt = v),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _published,
              onChanged: (v) => setState(() => _published = v),
              title: const Text('Publicada',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(_published
                  ? 'Los alumnos la verán dentro del periodo'
                  : 'Borrador: los alumnos no la ven'),
            ),
            if (_resultCount > 0)
              _Banner(
                color: const Color(0xFF2E7DD7),
                icon: Icons.info_outline_rounded,
                text: '$_resultCount alumno(s) ya realizaron esta evaluación.',
              ),
          ],
        ),
      ),
    );
  }

  Widget _selectedPanel() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PanelTitle(
                'Preguntas seleccionadas (${_selected.length}) · $_totalPoints pts'),
            if (_selected.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Marca preguntas del banco para agregarlas.\nPuedes arrastrarlas para cambiar el orden.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: CCColors.muted),
                ),
              )
            else
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _selected.length,
                onReorder: (oldI, newI) => setState(() {
                  if (newI > oldI) newI--;
                  _selected.insert(newI, _selected.removeAt(oldI));
                }),
                itemBuilder: (context, i) {
                  final q = _byId(_selected[i]);
                  return Container(
                    key: ValueKey(_selected[i]),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: CCColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_indicator_rounded),
                      ),
                      title: Text(
                        '${i + 1}. ${q?.statement ?? '(pregunta no disponible)'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(q == null
                          ? '—'
                          : '${scopeLabel(q, _cats, _groups)} · ${q.points} pt(s)'),
                      trailing: IconButton(
                        tooltip: 'Quitar',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            setState(() => _selected.removeAt(i)),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _bankPanel() {
    final items = _available;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Expanded(child: _PanelTitle('Banco de preguntas')),
              TextButton.icon(
                onPressed: () async {
                  await context.push(
                      '/admin/questions/new?category=${_categoryId ?? ''}');
                  final bank = await Api.questions();
                  if (mounted) setState(() => _bank = bank);
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nueva'),
              ),
            ]),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar…',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 8),
            Row(children: [
              TextButton(
                onPressed: () => setState(() {
                  for (final q in items) {
                    if (!_selected.contains(q.id)) _selected.add(q.id!);
                  }
                }),
                child: const Text('Seleccionar todas'),
              ),
              TextButton(
                onPressed: () => setState(() => _selected.clear()),
                child: const Text('Quitar todas'),
              ),
            ]),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No hay preguntas activas para esta categoría (ni exclusivas ni compartidas de su grupo).',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: CCColors.muted),
                ),
              ),
            for (final q in items)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _selected.contains(q.id),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(q.id!);
                  } else {
                    _selected.remove(q.id);
                  }
                }),
                title: Text(q.statement,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  '${scopeLabel(q, _cats, _groups)} · ${q.options.length} opciones · ${q.points} pt(s)'
                  '${q.mediaType != null ? ' · ${q.mediaType == 'video' ? '🎬' : '🖼️'}' : ''}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PanelTitle extends StatelessWidget {
  final String text;
  const _PanelTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text,
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: CCColors.primary)),
      );
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const _Banner({required this.color, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      );
}
