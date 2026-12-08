import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  Key _key = UniqueKey();

  void _refresh() => setState(() => _key = UniqueKey());

  Future<void> _edit([CategoryItem? c]) async {
    final name = TextEditingController(text: c?.name);
    final desc = TextEditingController(text: c?.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(c == null ? 'Nueva categoría' : 'Editar categoría'),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nombre (ej. Sub-15)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: desc,
              maxLines: 3,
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
      await Api.saveCategory(
          id: c?.id, name: name.text, description: desc.text);
      if (!mounted) return;
      showSnack(context, 'Categoría guardada');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete(CategoryItem c) async {
    final ok = await confirmDialog(context,
        title: 'Eliminar "${c.name}"',
        message:
            'Solo se puede eliminar si no tiene alumnos, preguntas ni evaluaciones asociadas.',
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

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      maxWidth: 900,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Categorías',
            subtitle: 'Cada categoría tiene su propio cuestionario y ranking.',
            trailing: FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nueva categoría'),
            ),
          ),
          FutureView<List<CategoryItem>>(
            key: _key,
            load: Api.categories,
            builder: (context, cats, _) {
              if (cats.isEmpty) {
                return const EmptyState(
                  icon: Icons.category_outlined,
                  title: 'Sin categorías',
                  message: 'Crea la primera categoría para empezar.',
                );
              }
              return ResponsiveGrid(
                desktop: 2,
                children: [
                  for (final c in cats)
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor:
                              CCColors.primary.withValues(alpha: 0.1),
                          child: const Icon(Icons.category_rounded,
                              color: CCColors.primary),
                        ),
                        title: Text(c.name,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(c.description ?? 'Sin descripción'),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'edit') _edit(c);
                            if (v == 'questions') {
                              context.go('/admin/questions?category=${c.id}');
                            }
                            if (v == 'delete') _delete(c);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Editar')),
                            PopupMenuItem(
                                value: 'questions',
                                child: Text('Ver preguntas')),
                            PopupMenuItem(
                                value: 'delete',
                                child: Text('Eliminar',
                                    style: TextStyle(color: CCColors.danger))),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
