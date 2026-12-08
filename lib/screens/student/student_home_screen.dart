import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../services/auth_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

class _HomeData {
  final List<Quiz> quizzes;
  final List<QuizResult> results;
  _HomeData(this.quizzes, this.results);

  bool attempted(String quizId) => results.any((r) => r.quizId == quizId);

  Quiz? get openQuiz {
    final open = quizzes.where((q) => q.isOpen).toList()
      ..sort((a, b) => a.closesAt.compareTo(b.closesAt));
    final pending = open.where((q) => !attempted(q.id));
    if (pending.isNotEmpty) return pending.first;
    return open.isEmpty ? null : open.first;
  }

  Quiz? get nextQuiz {
    final up = quizzes.where((q) => q.isUpcoming).toList()
      ..sort((a, b) => a.opensAt.compareTo(b.opensAt));
    return up.isEmpty ? null : up.first;
  }

  QuizResult? get lastResult => results.isEmpty ? null : results.first;
}

class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  Future<_HomeData> _load() async {
    final r = await Future.wait([Api.myQuizzes(), Api.myResults()]);
    return _HomeData(r[0] as List<Quiz>, r[1] as List<QuizResult>);
  }

  Future<void> _start(BuildContext context, Quiz quiz) async {
    final ok = await confirmDialog(
      context,
      title: '¿Listo para comenzar?',
      message:
          'Tienes un solo intento para "${quiz.title}". Una vez que envíes tus respuestas '
          'no podrás repetirlo. Asegúrate de tener buena conexión a internet.',
      confirm: 'Comenzar',
    );
    if (ok && context.mounted) context.go('/student/quiz/${quiz.id}');
  }

  @override
  Widget build(BuildContext context) {
    final p = AppAuth.instance.profile!;
    return FutureView<_HomeData>(
      load: _load,
      builder: (context, d, reload) {
        final open = d.openQuiz;
        final canTake = open != null && !d.attempted(open.id);
        final last = d.lastResult;

        return RefreshIndicator(
          onRefresh: () async => reload(),
          child: ResponsiveBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(
                  title: 'Hola, ${firstName(p.name)} 👋',
                  subtitle: p.category == null
                      ? 'Aún no tienes categoría asignada. Contacta a un administrador.'
                      : 'Categoría: ${p.category}',
                ),
                _QuizHero(
                  open: open,
                  next: d.nextQuiz,
                  attempted: open != null && d.attempted(open.id),
                  onStart: canTake ? () => _start(context, open!) : null,
                  onSeeResult: () {
                    final r = d.results.where((x) => x.quizId == open?.id);
                    if (r.isNotEmpty) context.go('/student/result/${r.first.id}');
                  },
                ),
                const SizedBox(height: 24),
                ResponsiveGrid(children: [
                  ActionCard(
                    icon: Icons.edit_note_rounded,
                    title: 'Realizar evaluación',
                    subtitle: canTake
                        ? 'Tienes una evaluación pendiente'
                        : 'No hay evaluaciones pendientes',
                    badge: canTake ? 'Disponible' : null,
                    onTap: canTake ? () => _start(context, open!) : null,
                  ),
                  ActionCard(
                    icon: Icons.fact_check_rounded,
                    title: 'Mi última calificación',
                    subtitle: last == null
                        ? 'Aún no has realizado evaluaciones'
                        : '${fmtPct(last.percentage)} · ${last.level}',
                    color: CCColors.success,
                    onTap: last == null
                        ? null
                        : () => context.go('/student/result/${last.id}'),
                  ),
                  ActionCard(
                    icon: Icons.emoji_events_rounded,
                    title: 'Top 10 de mi categoría',
                    subtitle: 'Mira quién lidera la tabla',
                    color: CCColors.warning,
                    onTap: () => context.go('/student/top10'),
                  ),
                ]),
                if (last != null) ...[
                  const SizedBox(height: 24),
                  _LastResultCard(result: last),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuizHero extends StatelessWidget {
  final Quiz? open;
  final Quiz? next;
  final bool attempted;
  final VoidCallback? onStart;
  final VoidCallback onSeeResult;

  const _QuizHero({
    required this.open,
    required this.next,
    required this.attempted,
    required this.onStart,
    required this.onSeeResult,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

    String eyebrow;
    String title;
    String body;
    Widget? action;
    IconData icon;

    if (open != null && !attempted) {
      eyebrow = 'EVALUACIÓN DISPONIBLE';
      title = open!.title;
      body = 'Cierra el ${fmtDateTime(open!.closesAt)}. '
          '${open!.description ?? 'Tienes un solo intento.'}';
      icon = Icons.play_circle_fill_rounded;
      action = FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: CCColors.accent,
          foregroundColor: CCColors.primaryDark,
        ),
        onPressed: onStart,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Comenzar evaluación'),
      );
    } else if (open != null && attempted) {
      eyebrow = 'EVALUACIÓN COMPLETADA';
      title = open!.title;
      body = '¡Buen trabajo! Ya enviaste tus respuestas. Revisa tu resultado y las respuestas correctas.';
      icon = Icons.verified_rounded;
      action = OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white70),
        ),
        onPressed: onSeeResult,
        icon: const Icon(Icons.visibility_rounded),
        label: const Text('Ver mi resultado'),
      );
    } else if (next != null) {
      eyebrow = 'PRÓXIMA EVALUACIÓN';
      title = next!.title;
      body = 'Estará disponible del ${fmtDateTime(next!.opensAt)} al ${fmtDateTime(next!.closesAt)}.';
      icon = Icons.schedule_rounded;
    } else {
      eyebrow = 'SIN EVALUACIONES ACTIVAS';
      title = 'Todo al día';
      body = 'Cuando se publique una nueva evaluación para tu categoría aparecerá aquí.';
      icon = Icons.task_alt_rounded;
    }

    return Container(
      padding: EdgeInsets.all(context.isMobile ? 22 : 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [CCColors.primary, CCColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: CCColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow,
                  style: t.labelMedium?.copyWith(
                      color: CCColors.accent,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(title,
                  style: t.headlineSmall?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(body,
                  style: t.bodyMedium?.copyWith(color: Colors.white70)),
              if (action != null) ...[const SizedBox(height: 20), action],
            ],
          ),
        ),
        if (!context.isMobile) ...[
          const SizedBox(width: 24),
          Icon(icon, size: 96, color: Colors.white.withValues(alpha: 0.18)),
        ],
      ]),
    );
  }
}

class _LastResultCard extends StatelessWidget {
  final QuizResult result;
  const _LastResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final info = Column(
      crossAxisAlignment:
          context.isMobile ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text('Tu última evaluación',
            style: t.labelLarge?.copyWith(color: CCColors.muted)),
        const SizedBox(height: 4),
        Text(result.quizTitle ?? 'Evaluación',
            textAlign: context.isMobile ? TextAlign.center : TextAlign.start,
            style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          StatusChip(
              label: result.level,
              color: levelColor(result.percentage),
              icon: Icons.star_rounded),
          StatusChip(
              label: '${result.score} / ${result.total} pts',
              color: CCColors.primary),
          StatusChip(
              label: fmtDate(result.createdAt), color: CCColors.muted),
        ]),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => context.go('/student/result/${result.id}'),
          icon: const Icon(Icons.fact_check_rounded),
          label: const Text('Revisar respuestas'),
        ),
      ],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: context.isMobile
            ? Column(children: [
                ScoreRing(percentage: result.percentage),
                const SizedBox(height: 20),
                info,
              ])
            : Row(children: [
                ScoreRing(percentage: result.percentage, size: 130),
                const SizedBox(width: 32),
                Expanded(child: info),
              ]),
      ),
    );
  }
}
