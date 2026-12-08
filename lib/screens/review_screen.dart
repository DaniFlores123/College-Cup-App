import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../services/auth_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/study_summary.dart';
import 'student/take_quiz_screen.dart' show OptionTile;

/// Revisión de un resultado: nota, respuestas del alumno y respuestas correctas.
/// La usan alumnos (su propio resultado) y administradores.
class ReviewScreen extends StatefulWidget {
  final String resultId;
  const ReviewScreen({super.key, required this.resultId});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _onlyWrong = false;

  Future<void> _allowRetry(QuizResult r) async {
    final ok = await confirmDialog(
      context,
      title: 'Permitir nuevo intento',
      message:
          'Se eliminará el resultado de ${r.studentName} y podrá volver a realizar la evaluación '
          'mientras esté abierta. Esta acción no se puede deshacer.',
      confirm: 'Eliminar resultado',
      danger: true,
    );
    if (!ok) return;
    try {
      await Api.deleteResult(r.id);
      if (!mounted) return;
      showSnack(context, 'Resultado eliminado');
      context.go('/admin/results');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = AppAuth.instance.profile!;
    return FutureView<Map<String, dynamic>>(
      load: () => Api.review(widget.resultId),
      builder: (context, data, _) {
        final result =
            QuizResult.fromMap(Map<String, dynamic>.from(data['result']));
        final questions = (data['questions'] as List? ?? [])
            .map((e) => PlayQuestion.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        final wrong = questions.where((q) => !q.isCorrect).length;
        final shown =
            _onlyWrong ? questions.where((q) => !q.isCorrect).toList() : questions;

        return ResponsiveBody(
          maxWidth: 900,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go(me.isStaff ? '/admin/results' : '/student'),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Volver'),
                ),
              ),
              const SizedBox(height: 8),
              _Summary(
                result: result,
                quizTitle: data['quiz_title'],
                correct: questions.length - wrong,
                totalQuestions: questions.length,
                showStudent: me.isStaff,
              ),
              if (me.isAdmin) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                        foregroundColor: CCColors.danger),
                    onPressed: () => _allowRetry(result),
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: const Text('Permitir nuevo intento'),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              StudySummaryCard(
                resultId: widget.resultId,
                isOwn: result.studentId == me.id,
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                spacing: 12,
                children: [
                  Text('Revisión de respuestas',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                          value: false,
                          label: Text('Todas (${questions.length})')),
                      ButtonSegment(
                          value: true, label: Text('Incorrectas ($wrong)')),
                    ],
                    selected: {_onlyWrong},
                    onSelectionChanged: (s) =>
                        setState(() => _onlyWrong = s.first),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (shown.isEmpty)
                const EmptyState(
                  icon: Icons.celebration_rounded,
                  title: '¡Perfecto!',
                  message: 'Respondiste todas las preguntas correctamente.',
                ),
              for (final q in shown) ...[
                _ReviewCard(
                  question: q,
                  number: questions.indexOf(q) + 1,
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Summary extends StatelessWidget {
  final QuizResult result;
  final String? quizTitle;
  final int correct;
  final int totalQuestions;
  final bool showStudent;

  const _Summary({
    required this.result,
    required this.quizTitle,
    required this.correct,
    required this.totalQuestions,
    required this.showStudent,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final color = levelColor(result.percentage);

    final stats = Wrap(spacing: 10, runSpacing: 10, children: [
      _Stat(label: 'Puntos', value: '${result.score}/${result.total}'),
      _Stat(label: 'Correctas', value: '$correct/$totalQuestions'),
      _Stat(label: 'Fecha', value: fmtDate(result.createdAt)),
    ]);

    final info = Column(
      crossAxisAlignment:
          context.isMobile ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        if (showStudent)
          Text('${result.studentName} · ${result.category ?? ''}',
              style: t.labelLarge?.copyWith(color: CCColors.muted)),
        Text(quizTitle ?? 'Evaluación',
            textAlign: context.isMobile ? TextAlign.center : TextAlign.start,
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        StatusChip(
            label: result.level, color: color, icon: Icons.star_rounded),
        const SizedBox(height: 16),
        stats,
      ],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: context.isMobile
            ? Column(children: [
                ScoreRing(percentage: result.percentage),
                const SizedBox(height: 16),
                info,
              ])
            : Row(children: [
                ScoreRing(percentage: result.percentage, size: 140),
                const SizedBox(width: 32),
                Expanded(child: info),
              ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: CCColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(fontSize: 12, color: CCColors.muted)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final PlayQuestion question;
  final int number;
  const _ReviewCard({required this.question, required this.number});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ok = question.isCorrect;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.isMobile ? 18 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Text('Pregunta $number',
                  style: t.labelLarge?.copyWith(color: CCColors.muted)),
              const Spacer(),
              StatusChip(
                label: ok
                    ? 'Correcta'
                    : (question.selectedOptionId == null
                        ? 'Sin responder'
                        : 'Incorrecta'),
                color: ok ? CCColors.success : CCColors.danger,
                icon: ok ? Icons.check_rounded : Icons.close_rounded,
              ),
            ]),
            const SizedBox(height: 10),
            Text(question.statement,
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            if ((question.mediaUrl ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              MediaView(
                  type: question.mediaType,
                  url: question.mediaUrl,
                  maxHeight: 260),
            ],
            const SizedBox(height: 16),
            for (var i = 0; i < question.options.length; i++) ...[
              OptionTile(
                letter: String.fromCharCode(65 + i),
                option: question.options[i],
                selected:
                    question.options[i].id == question.selectedOptionId,
                reviewCorrect: ok,
              ),
              const SizedBox(height: 8),
            ],
            if ((question.explanation ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: CCColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_rounded,
                        color: CCColors.warning),
                    const SizedBox(width: 10),
                    Expanded(child: Text(question.explanation!)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
