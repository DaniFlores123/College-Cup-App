import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Selector de categoría reutilizable (chips en escritorio, dropdown en móvil).
class CategoryPicker extends StatelessWidget {
  final List<CategoryItem> categories;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool allowAll;

  const CategoryPicker({
    super.key,
    required this.categories,
    required this.value,
    required this.onChanged,
    this.allowAll = true,
  });

  @override
  Widget build(BuildContext context) {
    if (context.isMobile || categories.length > 8) {
      return DropdownButtonFormField<String?>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Categoría',
          prefixIcon: Icon(Icons.category_outlined),
        ),
        items: [
          if (allowAll)
            const DropdownMenuItem<String?>(
                value: null, child: Text('Todas las categorías')),
          for (final c in categories)
            DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
        ],
        onChanged: onChanged,
      );
    }
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (allowAll)
        ChoiceChip(
          label: const Text('Todas'),
          selected: value == null,
          onSelected: (_) => onChanged(null),
        ),
      for (final c in categories)
        ChoiceChip(
          label: Text(c.name),
          selected: value == c.id,
          onSelected: (_) => onChanged(c.id),
        ),
    ]);
  }
}

class QuestionBankScreen extends StatefulWidget {
  final String? initialCategoryId;
  const QuestionBankScreen({super.key, this.initialCategoryId});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  List<CategoryItem> _cats = [];
  List<Question> _questions = [];
  String? _categoryId;
  String _search = '';
  bool _showInactive = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([Api.categories(), Api.questions()]);
      _cats = r[0] as List<CategoryItem>;
      _questions = r[1] as List<Question>;
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  String _catName(String id) =>
      _cats.where((c) => c.id == id).map((c) => c.name).firstOrNull ?? '—';

  List<Question> get _filtered => _questions.where((q) {
        if (_categoryId != null && q.categoryId != _categoryId) return false;
        if (!_showInactive && !q.isActive) return false;
        if (_search.isNotEmpty &&
            !q.statement.toLowerCase().contains(_search.toLowerCase())) {
          return false;
        }
        return true;
      }).toList();

  Future<void> _toggle(Question q) async {
    try {
      await Api.setQuestionActive(q.id!, !q.isActive);
      if (mounted) setState(() => q.isActive = !q.isActive);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete(Question q) async {
    final ok = await confirmDialog(context,
        title: 'Eliminar pregunta',
        message: '¿Seguro que deseas eliminar esta pregunta del banco?',
        confirm: 'Eliminar',
        danger: true);
    if (!ok) return;
    try {
      await Api.deleteQuestion(q.id!);
      if (!mounted) return;
      showSnack(context, 'Pregunta eliminada');
      _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _open(String path) async {
    await context.push(path);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return ResponsiveBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Banco de preguntas',
            subtitle: 'Preguntas de opción múltiple que puedes usar en las evaluaciones.',
            trailing: FilledButton.icon(
              onPressed: () => _open(
                  '/admin/questions/new${_categoryId == null ? '' : '?category=$_categoryId'}'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nueva pregunta'),
            ),
          ),
          if (_loading)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator()))
          else if (_error != null)
            EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'No se pudo cargar',
              message: _error,
              action: FilledButton(
                  onPressed: _load, child: const Text('Reintentar')),
            )
          else ...[
            CategoryPicker(
              categories: _cats,
              value: _categoryId,
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: context.isMobile ? double.infinity : 360,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar pregunta…',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                FilterChip(
                  label: const Text('Mostrar desactivadas'),
                  selected: _showInactive,
                  onSelected: (v) => setState(() => _showInactive = v),
                ),
                Text('${items.length} pregunta(s)',
                    style: const TextStyle(color: CCColors.muted)),
              ],
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              const EmptyState(
                icon: Icons.library_books_outlined,
                title: 'No hay preguntas',
                message: 'Crea tu primera pregunta con el botón "Nueva pregunta".',
              ),
            for (final q in items) ...[
              _QuestionTile(
                question: q,
                categoryName: _catName(q.categoryId),
                onEdit: () => _open('/admin/questions/${q.id}'),
                onToggle: () => _toggle(q),
                onDelete: () => _delete(q),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _QuestionTile extends StatelessWidget {
  final Question question;
  final String categoryName;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _QuestionTile({
    required this.question,
    required this.categoryName,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final q = question;
    final correct = q.options.where((o) => o.isCorrect).map((o) => o.content);
    return Opacity(
      opacity: q.isActive ? 1 : 0.55,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusChip(label: categoryName, color: CCColors.primary),
                        StatusChip(
                            label: '${q.points} pt(s)',
                            color: CCColors.warning),
                        if (q.mediaType == 'image')
                          const StatusChip(
                              label: 'Imagen',
                              color: Color(0xFF2E7DD7),
                              icon: Icons.image_rounded),
                        if (q.mediaType == 'video')
                          const StatusChip(
                              label: 'Video',
                              color: Color(0xFF6C4AB6),
                              icon: Icons.videocam_rounded),
                        if (!q.isActive)
                          const StatusChip(
                              label: 'Desactivada', color: CCColors.muted),
                      ]),
                      const SizedBox(height: 8),
                      Text(q.statement,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(
                        '${q.options.length} opciones · Correcta: ${correct.isEmpty ? '⚠️ sin definir' : correct.first}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: CCColors.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') onEdit();
                    if (v == 'toggle') onToggle();
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(
                        value: 'toggle',
                        child: Text(q.isActive ? 'Desactivar' : 'Activar')),
                    const PopupMenuItem(
                        value: 'delete',
                        child: Text('Eliminar',
                            style: TextStyle(color: CCColors.danger))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
