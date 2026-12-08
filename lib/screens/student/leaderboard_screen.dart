import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

/// Top 10 de la categoría. Si [categoryId] viene (admin), muestra esa categoría.
class LeaderboardScreen extends StatelessWidget {
  final String? categoryId;
  final bool embedded;
  const LeaderboardScreen({super.key, this.categoryId, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    return FutureView<Map<String, dynamic>>(
      key: ValueKey(categoryId),
      load: () => Api.top10(categoryId: categoryId),
      builder: (context, data, reload) {
        final rows = (data['rows'] as List? ?? [])
            .map((e) => LeaderboardRow.fromMap(Map<String, dynamic>.from(e)))
            .toList();

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!embedded)
              PageHeader(
                title: 'Top 10 🏆',
                subtitle: data['quiz_title'] == null
                    ? 'Tu categoría'
                    : '${data['category'] ?? ''} · ${data['quiz_title']}',
              ),
            if (rows.isEmpty)
              const EmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'Todavía no hay resultados',
                message: 'La tabla se llenará cuando los alumnos completen la evaluación.',
              )
            else ...[
              if (rows.length >= 3 && !context.isMobile) ...[
                _Podium(rows: rows.take(3).toList()),
                const SizedBox(height: 20),
              ],
              Card(
                child: Column(children: [
                  for (final r in rows) ...[
                    _Row(row: r),
                    if (r != rows.last) const Divider(height: 1),
                  ],
                ]),
              ),
            ],
          ],
        );

        return embedded ? content : ResponsiveBody(maxWidth: 820, child: content);
      },
    );
  }
}

Color _medal(int rank) => switch (rank) {
      1 => const Color(0xFFE9B10A),
      2 => const Color(0xFF9EA7B3),
      3 => const Color(0xFFC77B3B),
      _ => CCColors.primary,
    };

class _Row extends StatelessWidget {
  final LeaderboardRow row;
  const _Row({required this.row});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: row.isMe ? CCColors.accent.withValues(alpha: 0.14) : null,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor:
              row.rank <= 3 ? _medal(row.rank) : CCColors.primary.withValues(alpha: 0.08),
          foregroundColor: row.rank <= 3 ? Colors.white : CCColors.primary,
          child: Text('${row.rank}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(row.isMe ? '${row.name} (Tú)' : row.name,
                  style: TextStyle(
                      fontWeight: row.isMe ? FontWeight.w800 : FontWeight.w600)),
              Text('${row.score}/${row.total} pts · ${row.level}',
                  style: const TextStyle(color: CCColors.muted, fontSize: 12)),
            ],
          ),
        ),
        Text(fmtPct(row.percentage),
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: levelColor(row.percentage))),
      ]),
    );
  }
}

class _Podium extends StatelessWidget {
  final List<LeaderboardRow> rows;
  const _Podium({required this.rows});

  @override
  Widget build(BuildContext context) {
    Widget block(LeaderboardRow r, double h) => Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(Icons.emoji_events_rounded, color: _medal(r.rank), size: 36),
              const SizedBox(height: 6),
              Text(r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(fmtPct(r.percentage),
                  style: const TextStyle(color: CCColors.muted)),
              const SizedBox(height: 8),
              Container(
                height: h,
                decoration: BoxDecoration(
                  color: _medal(r.rank),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(14)),
                ),
                alignment: Alignment.center,
                child: Text('${r.rank}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        );

    return SizedBox(
      height: 240,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          block(rows[1], 90),
          const SizedBox(width: 12),
          block(rows[0], 130),
          const SizedBox(width: 12),
          block(rows[2], 70),
        ],
      ),
    );
  }
}
