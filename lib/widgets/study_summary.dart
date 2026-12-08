import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';

const _aiColor = Color(0xFF6C4AB6);

List<String> _strings(dynamic v) =>
    v is List ? v.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList() : [];

List<Map<String, dynamic>> _maps(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : [];

/// Contenedor morado común para los resúmenes con IA.
class _AiPanel extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _AiPanel({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: _aiColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: EdgeInsets.all(context.isMobile ? 18 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.auto_awesome_rounded, color: _aiColor),
                  const SizedBox(width: 8),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _aiColor)),
                ]),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final List<Widget> children;
  const _Block(
      {required this.icon,
      required this.color,
      required this.title,
      required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(title,
                style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          ]),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }
}

Widget _bullet(String text, {String? bold}) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('•  ', style: TextStyle(height: 1.4)),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              if (bold != null)
                TextSpan(
                    text: '$bold: ',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: text),
            ]),
            style: const TextStyle(height: 1.4),
          ),
        ),
      ]),
    );

Widget _loading(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: _aiColor)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(color: CCColors.muted))),
      ]),
    );

// =====================================================================
//  RESUMEN PERSONAL (alumno)
// =====================================================================
class StudySummaryCard extends StatefulWidget {
  final String resultId;

  /// true = lo ve el propio alumno; false = lo ve un administrador.
  final bool isOwn;
  const StudySummaryCard({super.key, required this.resultId, this.isOwn = true});

  @override
  State<StudySummaryCard> createState() => _StudySummaryCardState();
}

class _StudySummaryCardState extends State<StudySummaryCard> {
  Map<String, dynamic>? _summary;
  bool _checking = true;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    Api.savedStudySummary(widget.resultId).then((s) {
      if (mounted) setState(() {
        _summary = s;
        _checking = false;
      });
    });
  }

  Future<void> _generate() async {
    setState(() => _generating = true);
    try {
      final s = await Api.generateStudySummary(widget.resultId);
      if (mounted) setState(() => _summary = s);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isOwn ? 'Tu resumen de estudio' : 'Resumen de estudio del alumno';
    if (_checking) return const SizedBox.shrink();

    if (_summary == null) {
      return _AiPanel(
        title: title,
        child: _generating
            ? _loading('Analizando tus respuestas… esto toma unos segundos.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.isOwn
                        ? 'Descubre qué temas dominas, cuáles repasar y cómo vas mejorando.'
                        : 'Genera el resumen personal de este alumno con sus fortalezas y temas a repasar.',
                    style: const TextStyle(color: CCColors.muted),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _aiColor),
                    onPressed: _generate,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: Text(widget.isOwn ? 'Ver mi resumen' : 'Ver resumen del alumno'),
                  ),
                ],
              ),
      );
    }

    final s = _summary!;
    final strengths = _strings(s['strengths']);
    final review = _maps(s['to_review']);
    final progress = (s['progress'] ?? '').toString().trim();
    final advice = (s['advice'] ?? '').toString().trim();

    return _AiPanel(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if ((s['greeting'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(s['greeting'].toString(),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          if (strengths.isNotEmpty)
            _Block(
              icon: Icons.check_circle_rounded,
              color: CCColors.success,
              title: 'Lo que dominas',
              children: [for (final t in strengths) _bullet(t)],
            ),
          if (review.isNotEmpty)
            _Block(
              icon: Icons.push_pin_rounded,
              color: CCColors.warning,
              title: 'Para repasar',
              children: [
                for (final r in review)
                  _bullet((r['tip'] ?? '').toString(), bold: (r['topic'] ?? '').toString()),
              ],
            ),
          if (progress.isNotEmpty)
            _Block(
              icon: Icons.trending_up_rounded,
              color: const Color(0xFF2E7DD7),
              title: 'Tu progreso',
              children: [Text(progress, style: const TextStyle(height: 1.4))],
            ),
          if (advice.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: CCColors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.lightbulb_rounded, color: CCColors.warning),
                const SizedBox(width: 10),
                Expanded(child: Text(advice, style: const TextStyle(height: 1.4))),
              ]),
            ),
          const SizedBox(height: 10),
          const Text('Generado con IA · revísalo junto a tus respuestas.',
              style: TextStyle(fontSize: 11, color: CCColors.muted)),
        ],
      ),
    );
  }
}

// =====================================================================
//  RESUMEN GRUPAL (entrenadores)
// =====================================================================
class GroupSummaryCard extends StatefulWidget {
  final String quizId;

  /// Cuántos resultados tiene ahora la evaluación (para saber si hay datos nuevos).
  final int currentCount;
  const GroupSummaryCard({super.key, required this.quizId, required this.currentCount});

  @override
  State<GroupSummaryCard> createState() => _GroupSummaryCardState();
}

class _GroupSummaryCardState extends State<GroupSummaryCard> {
  Map<String, dynamic>? _row; // {summary, results_count, created_at}
  bool _checking = true;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    Api.savedGroupSummary(widget.quizId).then((r) {
      if (mounted) setState(() {
        _row = r;
        _checking = false;
      });
    });
  }

  Future<void> _generate() async {
    setState(() => _generating = true);
    try {
      final r = await Api.generateGroupSummary(widget.quizId);
      if (mounted) setState(() => _row = r);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) return const SizedBox.shrink();
    const title = 'Resumen de la evaluación';

    if (_row == null) {
      return _AiPanel(
        title: title,
        child: _generating
            ? _loading('Analizando los resultados del grupo… esto toma unos segundos.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.currentCount == 0
                        ? 'Estará disponible cuando al menos un alumno realice la evaluación.'
                        : 'Temas que el grupo domina, dónde falla más e ideas para el próximo entrenamiento.',
                    style: const TextStyle(color: CCColors.muted),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _aiColor),
                    onPressed: widget.currentCount == 0 ? null : _generate,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('Ver resumen de esta evaluación'),
                  ),
                ],
              ),
      );
    }

    final s = Map<String, dynamic>.from(_row!['summary'] as Map);
    final basedOn = int.tryParse('${_row!['results_count']}') ?? 0;
    final outdated = widget.currentCount > basedOn;
    final created = DateTime.tryParse('${_row!['created_at']}')?.toLocal();
    final strengths = _strings(s['strengths']);
    final weak = _maps(s['weak_topics']);
    final ideas = _strings(s['training_ideas']);

    return _AiPanel(
      title: title,
      trailing: outdated
          ? (_generating
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: _aiColor))
              : OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _aiColor,
                    side: const BorderSide(color: _aiColor),
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: _generate,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Actualizar'),
                ))
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Basado en $basedOn resultado(s) · ${fmtDateTime(created)}'
            '${outdated ? ' · hay ${widget.currentCount - basedOn} resultado(s) nuevo(s)' : ''}',
            style: TextStyle(
                fontSize: 12, color: outdated ? CCColors.warning : CCColors.muted),
          ),
          const SizedBox(height: 12),
          if ((s['overview'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(s['overview'].toString(),
                  style: const TextStyle(fontSize: 15, height: 1.4)),
            ),
          if (strengths.isNotEmpty)
            _Block(
              icon: Icons.check_circle_rounded,
              color: CCColors.success,
              title: 'Lo que el grupo domina',
              children: [for (final t in strengths) _bullet(t)],
            ),
          if (weak.isNotEmpty)
            _Block(
              icon: Icons.warning_amber_rounded,
              color: CCColors.danger,
              title: 'Temas a reforzar',
              children: [
                for (final w in weak)
                  _bullet(
                    '${w['detail'] ?? ''} ${w['suggestion'] ?? ''}'.trim(),
                    bold: (w['topic'] ?? '').toString(),
                  ),
              ],
            ),
          if (ideas.isNotEmpty)
            _Block(
              icon: Icons.sports_soccer_rounded,
              color: const Color(0xFF2E7DD7),
              title: 'Ideas para el próximo entrenamiento',
              children: [for (final t in ideas) _bullet(t)],
            ),
          const Text('Generado con IA a partir de los resultados del grupo.',
              style: TextStyle(fontSize: 11, color: CCColors.muted)),
        ],
      ),
    );
  }
}
