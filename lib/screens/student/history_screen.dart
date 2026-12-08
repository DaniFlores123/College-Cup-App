import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

/// Calificaciones del alumno (la más reciente destacada).
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureView<List<QuizResult>>(
      load: Api.myResults,
      builder: (context, results, reload) {
        return ResponsiveBody(
          maxWidth: 900,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                title: 'Mis calificaciones',
                subtitle: 'Toca una evaluación para ver tus respuestas y las correctas.',
              ),
              if (results.isEmpty)
                EmptyState(
                  icon: Icons.assignment_outlined,
                  title: 'Aún no tienes calificaciones',
                  message: 'Cuando completes una evaluación verás aquí tu resultado.',
                  action: FilledButton(
                    onPressed: () => context.go('/student'),
                    child: const Text('Ir al inicio'),
                  ),
                ),
              for (var i = 0; i < results.length; i++) ...[
                _ResultTile(result: results[i], highlight: i == 0),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ResultTile extends StatelessWidget {
  final QuizResult result;
  final bool highlight;
  const _ResultTile({required this.result, required this.highlight});

  @override
  Widget build(BuildContext context) {
    final color = levelColor(result.percentage);
    return Card(
      shape: highlight
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: CCColors.accent, width: 2),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/student/result/${result.id}'),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            ScoreRing(percentage: result.percentage, size: 64),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (highlight)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: StatusChip(
                          label: 'Última evaluación',
                          color: CCColors.warning,
                          icon: Icons.new_releases_rounded),
                    ),
                  Text(result.quizTitle ?? 'Evaluación',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(
                    '${result.score}/${result.total} pts · ${fmtDate(result.createdAt)}',
                    style: const TextStyle(color: CCColors.muted),
                  ),
                ],
              ),
            ),
            if (!context.isMobile) StatusChip(label: result.level, color: color),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: CCColors.muted),
          ]),
        ),
      ),
    );
  }
}
