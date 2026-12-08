import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../services/auth_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/csv.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

/// Resultados por persona.
class StudentDetailScreen extends StatefulWidget {
  final String studentId;
  const StudentDetailScreen({super.key, required this.studentId});

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  Key _key = UniqueKey();

  Future<(Profile?, List<QuizResult>, List<CategoryItem>)> _load() async {
    final r = await Future.wait([
      Api.profileById(widget.studentId),
      Api.results(studentId: widget.studentId),
      Api.categories(),
    ]);
    return (
      r[0] as Profile?,
      r[1] as List<QuizResult>,
      r[2] as List<CategoryItem>
    );
  }

  Future<void> _edit(Profile s, List<CategoryItem> cats) async {
    final name = TextEditingController(text: s.name);
    String? cat = s.categoryId;
    final isAdmin = AppAuth.instance.profile!.isAdmin;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar alumno'),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: cat,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Categoría',
                helperText: isAdmin ? null : 'Solo un administrador puede cambiarla',
              ),
              items: [
                for (final c in cats)
                  DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
              ],
              onChanged: isAdmin ? (v) => cat = v : null,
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
    if (ok != true) return;
    try {
      await Api.updateStudent(s.id, name: name.text, categoryId: cat);
      if (!mounted) return;
      showSnack(context, 'Alumno actualizado');
      setState(() => _key = UniqueKey());
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      maxWidth: 900,
      child: FutureView<(Profile?, List<QuizResult>, List<CategoryItem>)>(
        key: _key,
        load: _load,
        builder: (context, data, _) {
          final (student, results, cats) = data;
          if (student == null) {
            return const EmptyState(
                icon: Icons.person_off_rounded, title: 'Alumno no encontrado');
          }
          final avg = results.isEmpty
              ? null
              : results.map((r) => r.percentage).reduce((a, b) => a + b) /
                  results.length;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/admin/students'),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Alumnos'),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Wrap(
                    spacing: 20,
                    runSpacing: 16,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: CCColors.primary,
                          foregroundColor: Colors.white,
                          child: Text(student.initials,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 16),
                        Flexible(
                          child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(student.name,
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700)),
                            Text(student.email,
                                style: const TextStyle(color: CCColors.muted)),
                            const SizedBox(height: 6),
                            StatusChip(
                                label: student.category ?? 'Sin categoría',
                                color: CCColors.primary),
                          ],
                          ),
                        ),
                      ]),
                      Wrap(spacing: 10, runSpacing: 10, children: [
                        OutlinedButton.icon(
                          onPressed: () => _edit(student, cats),
                          icon: const Icon(Icons.edit_rounded),
                          label: const Text('Editar'),
                        ),
                        FilledButton.icon(
                          onPressed: results.isEmpty
                              ? null
                              : () {
                                  try {
                                    exportResultsCsv(results,
                                        name: 'resultados_${student.name}');
                                  } catch (e) {
                                    showSnack(context, friendlyError(e),
                                        error: true);
                                  }
                                },
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Exportar'),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ResponsiveGrid(desktop: 3, spacing: 12, children: [
                _Mini(label: 'Evaluaciones', value: '${results.length}'),
                _Mini(
                    label: 'Promedio',
                    value: avg == null ? '—' : fmtPct(avg),
                    color: avg == null ? null : levelColor(avg)),
                _Mini(
                    label: 'Última',
                    value: results.isEmpty
                        ? '—'
                        : fmtPct(results.first.percentage)),
              ]),
              const SizedBox(height: 20),
              const Text('Historial',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (results.isEmpty)
                const EmptyState(
                    icon: Icons.assignment_outlined,
                    title: 'Este alumno aún no ha realizado evaluaciones'),
              for (final r in results) ...[
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () => context.go('/admin/results/${r.id}'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: ScoreRing(percentage: r.percentage, size: 46),
                    title: Text(r.quizTitle ?? 'Evaluación',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${r.score}/${r.total} pts · ${r.level} · ${fmtDate(r.createdAt)}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Mini({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: CCColors.muted)),
              const SizedBox(height: 4),
              Text(value,
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: color ?? CCColors.text)),
            ],
          ),
        ),
      );
}
