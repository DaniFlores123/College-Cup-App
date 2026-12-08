import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

class TakeQuizScreen extends StatefulWidget {
  final String quizId;
  const TakeQuizScreen({super.key, required this.quizId});

  @override
  State<TakeQuizScreen> createState() => _TakeQuizScreenState();
}

class _TakeQuizScreenState extends State<TakeQuizScreen> {
  List<PlayQuestion> _questions = [];
  Map<String, dynamic>? _quiz;
  final Map<String, String> _answers = {};
  int _index = 0;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        Api.quizRow(widget.quizId),
        Api.startQuiz(widget.quizId),
      ]);
      _quiz = results[0] as Map<String, dynamic>?;
      _questions = results[1] as List<PlayQuestion>;
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  int get _answered => _answers.length;

  Future<void> _exit() async {
    if (_answers.isEmpty) {
      context.go('/student');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: '¿Salir de la evaluación?',
      message:
          'Tus respuestas NO se han enviado y se perderán. Podrás volver a entrar mientras la evaluación esté abierta.',
      confirm: 'Salir',
      danger: true,
    );
    if (ok && mounted) context.go('/student');
  }

  Future<void> _submit() async {
    final missing = _questions.length - _answered;
    final ok = await confirmDialog(
      context,
      title: 'Enviar respuestas',
      message: missing > 0
          ? 'Tienes $missing pregunta(s) sin responder, contarán como incorrectas. ¿Deseas enviar de todas formas?'
          : 'Respondiste todas las preguntas. Una vez enviadas no podrás cambiarlas.',
      confirm: 'Enviar',
    );
    if (!ok) return;

    setState(() => _sending = true);
    try {
      final resultId = await Api.submitQuiz(widget.quizId, _answers);
      if (!mounted) return;
      showSnack(context, '¡Evaluación enviada! 🎉');
      context.go('/student/result/$resultId');
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Salir',
            icon: const Icon(Icons.close_rounded),
            onPressed: _sending ? null : _exit,
          ),
          title: Text(_quiz?['title'] ?? 'Evaluación'),
          bottom: _questions.isEmpty
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(6),
                  child: LinearProgressIndicator(
                    value: _answered / _questions.length,
                    minHeight: 6,
                    backgroundColor: Colors.white24,
                    valueColor:
                        const AlwaysStoppedAnimation(CCColors.accent),
                  ),
                ),
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyState(
        icon: Icons.block_rounded,
        title: 'No puedes realizar esta evaluación',
        message: _error,
        action: FilledButton(
          onPressed: () => context.go('/student'),
          child: const Text('Volver al inicio'),
        ),
      );
    }
    if (_questions.isEmpty) {
      return EmptyState(
        icon: Icons.help_outline_rounded,
        title: 'Esta evaluación aún no tiene preguntas',
        action: FilledButton(
          onPressed: () => context.go('/student'),
          child: const Text('Volver al inicio'),
        ),
      );
    }

    final wide = context.width >= 1000;
    final question = _QuestionCard(
      question: _questions[_index],
      number: _index + 1,
      total: _questions.length,
      selected: _answers[_questions[_index].id],
      onSelect: (optId) =>
          setState(() => _answers[_questions[_index].id] = optId),
    );

    final nav = _Navigator(
      total: _questions.length,
      current: _index,
      isAnswered: (i) => _answers.containsKey(_questions[i].id),
      onTap: (i) => setState(() => _index = i),
    );

    final isLast = _index == _questions.length - 1;
    final controls = Row(children: [
      if (_index > 0)
        OutlinedButton.icon(
          onPressed: () => setState(() => _index--),
          icon: const Icon(Icons.arrow_back_rounded),
          label: Text(context.isMobile ? '' : 'Anterior'),
        ),
      const Spacer(),
      if (!isLast)
        FilledButton.icon(
          onPressed: () => setState(() => _index++),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('Siguiente'),
        ),
      // El botón Enviar solo aparece en la última pregunta
      if (isLast) ...[
        const SizedBox(width: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: CCColors.success,
          ),
          onPressed: _sending ? null : _submit,
          icon: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded),
          label: const Text('Enviar'),
        ),
      ],
    ]);

    final closes = _quiz?['closes_at'] == null
        ? null
        : DateTime.tryParse(_quiz!['closes_at'])?.toLocal();

    final info = Row(children: [
      StatusChip(
        label: '$_answered de ${_questions.length} respondidas',
        color: CCColors.primary,
        icon: Icons.check_circle_rounded,
      ),
      const Spacer(),
      if (closes != null && !context.isMobile)
        StatusChip(
          label: 'Cierra: ${fmtDateTime(closes)}',
          color: CCColors.warning,
          icon: Icons.schedule_rounded,
        ),
    ]);

    if (wide) {
      return ResponsiveBody(
        maxWidth: 1200,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(children: [
                info,
                const SizedBox(height: 16),
                question,
                const SizedBox(height: 20),
                controls,
              ]),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 280,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Preguntas',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      nav,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(children: [
      Expanded(
        child: ResponsiveBody(
          maxWidth: 760,
          child: Column(children: [
            info,
            const SizedBox(height: 12),
            SizedBox(height: 44, child: nav),
            const SizedBox(height: 12),
            question,
          ]),
        ),
      ),
      SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -4)),
            ],
          ),
          child: controls,
        ),
      ),
    ]);
  }
}

class _QuestionCard extends StatelessWidget {
  final PlayQuestion question;
  final int number;
  final int total;
  final String? selected;
  final ValueChanged<String> onSelect;

  const _QuestionCard({
    required this.question,
    required this.number,
    required this.total,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.isMobile ? 18 : 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Text('Pregunta $number de $total',
                  style: t.labelLarge?.copyWith(color: CCColors.muted)),
              const Spacer(),
              StatusChip(
                  label: '${question.points} pt${question.points == 1 ? '' : 's'}',
                  color: CCColors.warning),
            ]),
            const SizedBox(height: 12),
            Text(question.statement,
                style: t.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600, height: 1.35)),
            if ((question.mediaUrl ?? '').isNotEmpty) ...[
              const SizedBox(height: 16),
              MediaView(
                  key: ValueKey(question.id),
                  type: question.mediaType,
                  url: question.mediaUrl),
            ],
            const SizedBox(height: 20),
            for (var i = 0; i < question.options.length; i++) ...[
              OptionTile(
                letter: String.fromCharCode(65 + i),
                option: question.options[i],
                selected: selected == question.options[i].id,
                onTap: () => onSelect(question.options[i].id!),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opción de respuesta. También se usa en la revisión (con colores de acierto).
class OptionTile extends StatelessWidget {
  final String letter;
  final QuestionOption option;
  final bool selected;
  final VoidCallback? onTap;

  /// null = modo examen; true/false = modo revisión.
  final bool? reviewCorrect;

  const OptionTile({
    super.key,
    required this.letter,
    required this.option,
    required this.selected,
    this.onTap,
    this.reviewCorrect,
  });

  @override
  Widget build(BuildContext context) {
    Color border = Colors.black.withValues(alpha: 0.12);
    Color bg = Colors.white;
    Color badge = CCColors.primary.withValues(alpha: 0.08);
    Color badgeText = CCColors.primary;
    IconData? trailing;
    Color? trailingColor;

    if (reviewCorrect == null) {
      if (selected) {
        border = CCColors.primary;
        bg = CCColors.primary.withValues(alpha: 0.06);
        badge = CCColors.primary;
        badgeText = Colors.white;
      }
    } else {
      if (option.isCorrect) {
        border = CCColors.success;
        bg = CCColors.success.withValues(alpha: 0.08);
        badge = CCColors.success;
        badgeText = Colors.white;
        trailing = Icons.check_circle_rounded;
        trailingColor = CCColors.success;
      } else if (selected) {
        border = CCColors.danger;
        bg = CCColors.danger.withValues(alpha: 0.07);
        badge = CCColors.danger;
        badgeText = Colors.white;
        trailing = Icons.cancel_rounded;
        trailingColor = CCColors.danger;
      }
    }

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border, width: selected || trailing != null ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: badge, shape: BoxShape.circle),
              child: Text(letter,
                  style: TextStyle(
                      color: badgeText, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (option.content.isNotEmpty)
                    Text(option.content, style: const TextStyle(fontSize: 15)),
                  if ((option.mediaUrl ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    MediaView(url: option.mediaUrl, maxHeight: 180),
                  ],
                  if (reviewCorrect != null && selected)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('Tu respuesta',
                          style: TextStyle(
                              fontSize: 12,
                              color: CCColors.muted,
                              fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
            if (trailing != null) Icon(trailing, color: trailingColor),
          ]),
        ),
      ),
    );
  }
}

class _Navigator extends StatelessWidget {
  final int total;
  final int current;
  final bool Function(int) isAnswered;
  final ValueChanged<int> onTap;

  const _Navigator({
    required this.total,
    required this.current,
    required this.isAnswered,
    required this.onTap,
  });

  Widget _dot(int i) {
    final answered = isAnswered(i);
    final isCurrent = i == current;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onTap(i),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: answered ? CCColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isCurrent ? CCColors.accent : Colors.black12,
            width: isCurrent ? 3 : 1,
          ),
        ),
        child: Text('${i + 1}',
            style: TextStyle(
                color: answered ? Colors.white : CCColors.text,
                fontWeight: FontWeight.w600)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // En móvil: fila horizontal desplazable; en escritorio: cuadrícula.
      if (c.maxHeight.isFinite && c.maxHeight < 60) {
        return ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: total,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => _dot(i),
        );
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (var i = 0; i < total; i++) _dot(i)],
      );
    });
  }
}
