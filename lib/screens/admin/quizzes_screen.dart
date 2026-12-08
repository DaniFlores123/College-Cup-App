import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

({String label, Color color, IconData icon}) quizStatus(Quiz q) {
  if (!q.isPublished) {
    return (label: 'Borrador', color: CCColors.muted, icon: Icons.edit_rounded);
  }
  if (q.isUpcoming) {
    return (
      label: 'Programada',
      color: const Color(0xFF2E7DD7),
      icon: Icons.schedule_rounded
    );
  }
  if (q.isClosed) {
    return (label: 'Cerrada', color: CCColors.danger, icon: Icons.lock_rounded);
  }
  return (
    label: 'Abierta',
    color: CCColors.success,
    icon: Icons.play_circle_rounded
  );
}

class QuizzesScreen extends StatefulWidget {
  const QuizzesScreen({super.key});

  @override
  State<QuizzesScreen> createState() => _QuizzesScreenState();
}

class _QuizzesScreenState extends State<QuizzesScreen> {
  Key _key = UniqueKey();
  void _refresh() => setState(() => _key = UniqueKey());

  Future<void> _open(String path) async {
    await context.push(path);
    _refresh();
  }

  Future<void> _togglePublish(Quiz q) async {
    try {
      await Api.setQuizPublished(q.id, !q.isPublished);
      if (!mounted) return;
      showSnack(context, q.isPublished ? 'Evaluación despublicada' : 'Evaluación publicada ✅');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete(Quiz q) async {
    final ok = await confirmDialog(context,
        title: 'Eliminar "${q.title}"',
        message: 'Esta acción no se puede deshacer.',
        confirm: 'Eliminar',
        danger: true);
    if (!ok) return;
    try {
      await Api.deleteQuiz(q.id);
      if (!mounted) return;
      showSnack(context, 'Evaluación eliminada');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Evaluaciones',
            subtitle:
                'Un cuestionario por categoría, con periodo de disponibilidad y un solo intento.',
            trailing: FilledButton.icon(
              onPressed: () => _open('/admin/quizzes/new'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nueva evaluación'),
            ),
          ),
          FutureView<List<Quiz>>(
            key: _key,
            load: () => Api.quizzes(),
            builder: (context, quizzes, _) {
              if (quizzes.isEmpty) {
                return EmptyState(
                  icon: Icons.quiz_outlined,
                  title: 'Aún no hay evaluaciones',
                  message:
                      'Primero agrega preguntas al banco y luego crea la evaluación de cada categoría.',
                  action: FilledButton(
                    onPressed: () => _open('/admin/quizzes/new'),
                    child: const Text('Crear evaluación'),
                  ),
                );
              }
              return ResponsiveGrid(
                desktop: 2,
                children: [
                  for (final q in quizzes)
                    _QuizCard(
                      quiz: q,
                      onEdit: () => _open('/admin/quizzes/${q.id}'),
                      onPublish: () => _togglePublish(q),
                      onResults: () =>
                          context.go('/admin/results?quiz=${q.id}'),
                      onDelete: () => _delete(q),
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

class _QuizCard extends StatelessWidget {
  final Quiz quiz;
  final VoidCallback onEdit, onPublish, onResults, onDelete;

  const _QuizCard({
    required this.quiz,
    required this.onEdit,
    required this.onPublish,
    required this.onResults,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final st = quizStatus(quiz);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                StatusChip(label: st.label, color: st.color, icon: st.icon),
                const SizedBox(width: 8),
                Flexible(
                  child: StatusChip(
                      label: quiz.categoryName ?? '—', color: CCColors.primary),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    switch (v) {
                      case 'edit':
                        onEdit();
                      case 'publish':
                        onPublish();
                      case 'results':
                        onResults();
                      case 'delete':
                        onDelete();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(
                        value: 'publish',
                        child: Text(
                            quiz.isPublished ? 'Despublicar' : 'Publicar')),
                    const PopupMenuItem(
                        value: 'results', child: Text('Ver resultados')),
                    const PopupMenuItem(
                        value: 'delete',
                        child: Text('Eliminar',
                            style: TextStyle(color: CCColors.danger))),
                  ],
                ),
              ]),
              const SizedBox(height: 8),
              Text(quiz.title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.event_rounded, size: 16, color: CCColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${fmtDateTime(quiz.opensAt)} → ${fmtDateTime(quiz.closesAt)}',
                    style: const TextStyle(color: CCColors.muted, fontSize: 13),
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.help_outline_rounded,
                    size: 16, color: CCColors.muted),
                const SizedBox(width: 6),
                Text('${quiz.questionCount} pregunta(s)',
                    style:
                        const TextStyle(color: CCColors.muted, fontSize: 13)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
