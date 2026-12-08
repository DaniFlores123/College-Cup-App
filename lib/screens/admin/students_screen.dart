import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String _search = '';
  String? _category;

  Future<(List<Profile>, List<CategoryItem>)> _load() async {
    final r = await Future.wait([Api.students(), Api.categories()]);
    return (r[0] as List<Profile>, r[1] as List<CategoryItem>);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      maxWidth: 1000,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(
            title: 'Alumnos',
            subtitle: 'Selecciona un alumno para ver sus resultados.',
          ),
          FutureView<(List<Profile>, List<CategoryItem>)>(
            load: _load,
            builder: (context, data, _) {
              final (students, cats) = data;
              final list = students.where((s) {
                if (_category != null && s.categoryId != _category) return false;
                if (_search.isEmpty) return true;
                final q = _search.toLowerCase();
                return s.name.toLowerCase().contains(q) ||
                    s.email.toLowerCase().contains(q);
              }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(spacing: 14, runSpacing: 14, children: [
                    SizedBox(
                      width: context.isMobile ? double.infinity : 340,
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Buscar por nombre o correo…',
                          prefixIcon: Icon(Icons.search_rounded),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    SizedBox(
                      width: context.isMobile ? double.infinity : 240,
                      child: DropdownButtonFormField<String?>(
                        initialValue: _category,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Categoría', isDense: true),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('Todas')),
                          for (final c in cats)
                            DropdownMenuItem<String?>(
                                value: c.id, child: Text(c.name)),
                        ],
                        onChanged: (v) => setState(() => _category = v),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Text('${list.length} alumno(s)',
                      style: const TextStyle(color: CCColors.muted)),
                  const SizedBox(height: 10),
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.person_search_rounded,
                      title: 'No se encontraron alumnos',
                    )
                  else
                    ResponsiveGrid(
                      desktop: 2,
                      spacing: 12,
                      children: [
                        for (final s in list)
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              onTap: () => context.go('/admin/students/${s.id}'),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              leading: CircleAvatar(
                                backgroundColor:
                                    CCColors.primary.withValues(alpha: 0.1),
                                foregroundColor: CCColors.primary,
                                child: Text(s.initials),
                              ),
                              title: Text(s.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  '${s.email}\n${s.category ?? 'Sin categoría'}'),
                              isThreeLine: true,
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                      ],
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
