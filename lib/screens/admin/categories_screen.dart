import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/question_scope.dart';

/// Categorías y grupos de preguntas compartidas.
/// Las categorías de un mismo grupo comparten preguntas, pero cada
/// categoría sigue teniendo sus propias evaluaciones.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  Key _key = UniqueKey();
  List<QuestionGroup> _groups = [];

  void _refresh() => setState(() => _key = UniqueKey());

  Future<(List<CategoryItem>, List<QuestionGroup>)> _load() async {
    final r = await Future.wait([Api.categories(), Api.questionGroups()]);
    _groups = r[1] as List<QuestionGroup>;
    return (r[0] as List<CategoryItem>, _groups);
  }

  // ------------------------------------------------------------ categoría
  Future<void> _editCategory([CategoryItem? c, String? presetGroupId]) async {
    final name = TextEditingController(text: c?.name);
    final desc = TextEditingController(text: c?.description);
    String? groupId = c?.groupId ?? presetGroupId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(c == null ? 'Nueva categoría' : 'Editar categoría'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration:
                    const InputDecoration(labelText: 'Nombre (ej. U14)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: desc,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Descripción (opcional)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: groupId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Grupo de preguntas compartidas',
                  prefixIcon: Icon(Icons.groups_rounded),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('Ninguno (solo preguntas propias)')),
                  for (final g in _groups)
                    DropdownMenuItem<String?>(value: g.id, child: Text(g.name)),
                ],
                onChanged: (v) => setD(() => groupId = v),
              ),
              const SizedBox(height: 8),
              const Text(
                'La categoría podrá usar las preguntas compartidas de su grupo y '
                'también las preguntas exclusivas que crees para ella.',
                style: TextStyle(fontSize: 12, color: CCColors.muted),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    try {
      await Api.saveCategory(
          id: c?.id,
          name: name.text,
          description: desc.text,
          groupId: groupId);
      if (!mounted) return;
      showSnack(context, 'Categoría guardada');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _deleteCategory(CategoryItem c) async {
    final ok = await confirmDialog(context,
        title: 'Eliminar "${c.name}"',
        message:
            'Solo se puede eliminar si no tiene alumnos, preguntas exclusivas ni evaluaciones asociadas.',
        confirm: 'Eliminar',
        danger: true);
    if (!ok) return;
    try {
      await Api.deleteCategory(c.id);
      if (!mounted) return;
      showSnack(context, 'Categoría eliminada');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  // ---------------------------------------------------------------- grupo
  Future<void> _editGroup([QuestionGroup? g]) async {
    final name = TextEditingController(text: g?.name);
    final desc = TextEditingController(text: g?.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(g == null ? 'Nuevo grupo' : 'Editar grupo'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration:
                  const InputDecoration(labelText: 'Nombre (ej. Fútbol 11)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: desc,
              maxLines: 2,
              decoration:
                  const InputDecoration(labelText: 'Descripción (opcional)'),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    try {
      await Api.saveQuestionGroup(
          id: g?.id, name: name.text, description: desc.text);
      if (!mounted) return;
      showSnack(context, 'Grupo guardado');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _deleteGroup(QuestionGroup g) async {
    final ok = await confirmDialog(context,
        title: 'Eliminar grupo "${g.name}"',
        message:
            'Sus categorías quedarán sin grupo. Solo se puede eliminar si no tiene preguntas compartidas.',
        confirm: 'Eliminar',
        danger: true);
    if (!ok) return;
    try {
      await Api.deleteQuestionGroup(g.id);
      if (!mounted) return;
      showSnack(context, 'Grupo eliminado');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  // ------------------------------------------------------------------- UI
  Widget _categoryTile(CategoryItem c) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: CCColors.primary.withValues(alpha: 0.1),
        child: const Icon(Icons.category_rounded,
            color: CCColors.primary, size: 18),
      ),
      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: (c.description ?? '').isEmpty ? null : Text(c.description!),
      trailing: PopupMenuButton<String>(
        onSelected: (v) {
          if (v == 'edit') _editCategory(c);
          if (v == 'questions') context.go('/admin/questions?category=${c.id}');
          if (v == 'delete') _deleteCategory(c);
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Editar / cambiar grupo')),
          PopupMenuItem(value: 'questions', child: Text('Ver sus preguntas')),
          PopupMenuItem(
              value: 'delete',
              child: Text('Eliminar', style: TextStyle(color: CCColors.danger))),
        ],
      ),
    );
  }

  Widget _groupCard(QuestionGroup? g, List<CategoryItem> cats) {
    final isNone = g == null;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
            color: isNone
                ? Colors.black.withValues(alpha: 0.06)
                : sharedColor.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(isNone ? Icons.person_pin_rounded : Icons.groups_rounded,
                  color: isNone ? CCColors.muted : sharedColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g == null ? 'Sin grupo' : g.name,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: isNone ? CCColors.muted : sharedColor)),
                    Text(
                      g == null
                          ? 'Estas categorías solo usan sus preguntas propias.'
                          : '${(g.description ?? '').isEmpty ? '' : '${g.description} · '}'
                              '${cats.length} categoría(s) comparten preguntas',
                      style:
                          const TextStyle(fontSize: 12, color: CCColors.muted),
                    ),
                  ],
                ),
              ),
              if (g != null)
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'add') _editCategory(null, g.id);
                    if (v == 'edit') _editGroup(g);
                    if (v == 'questions') {
                      context.go('/admin/questions?group=${g.id}');
                    }
                    if (v == 'delete') _deleteGroup(g);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'questions',
                        child: Text('Ver preguntas compartidas')),
                    PopupMenuItem(
                        value: 'add', child: Text('Nueva categoría en este grupo')),
                    PopupMenuItem(value: 'edit', child: Text('Renombrar grupo')),
                    PopupMenuItem(
                        value: 'delete',
                        child: Text('Eliminar grupo',
                            style: TextStyle(color: CCColors.danger))),
                  ],
                ),
            ]),
            const SizedBox(height: 6),
            if (cats.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('Sin categorías. Asigna categorías desde "Editar".',
                    style: TextStyle(color: CCColors.muted)),
              ),
            for (final c in cats) _categoryTile(c),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      maxWidth: 1000,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Categorías y grupos',
            subtitle:
                'Las categorías de un mismo grupo comparten preguntas. Cada categoría sigue teniendo sus propias evaluaciones.',
            trailing: Wrap(spacing: 10, runSpacing: 10, children: [
              OutlinedButton.icon(
                onPressed: () => _editGroup(),
                icon: const Icon(Icons.group_add_rounded),
                label: const Text('Nuevo grupo'),
              ),
              FilledButton.icon(
                onPressed: () => _editCategory(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nueva categoría'),
              ),
            ]),
          ),
          FutureView<(List<CategoryItem>, List<QuestionGroup>)>(
            key: _key,
            load: _load,
            builder: (context, data, _) {
              final (cats, groups) = data;
              final noGroup = cats
                  .where((c) => c.groupId == null ||
                      !groups.any((g) => g.id == c.groupId))
                  .toList();
              return ResponsiveGrid(
                desktop: 2,
                children: [
                  for (final g in groups)
                    _groupCard(g, categoriesOfGroup(cats, g.id)),
                  if (noGroup.isNotEmpty) _groupCard(null, noGroup),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
