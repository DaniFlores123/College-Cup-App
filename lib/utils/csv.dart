import 'package:intl/intl.dart';

import '../models/models.dart';
import 'web_helpers.dart';

String _esc(Object? v) {
  final s = (v ?? '').toString();
  if (s.contains(RegExp(r'[",\n;]'))) return '"${s.replaceAll('"', '""')}"';
  return s;
}

/// Exporta resultados a CSV (se abre directo en Excel / Google Sheets).
void exportResultsCsv(
  List<QuizResult> results, {
  String name = 'resultados',
  List<Profile> pending = const [],
  String? quizTitle,
}) {
  final df = DateFormat('yyyy-MM-dd HH:mm');
  final rows = <List<Object?>>[
    [
      'Alumno',
      'Correo',
      'Categoría',
      'Cuestionario',
      'Puntos',
      'Total',
      'Porcentaje',
      'Nivel',
      'Fecha',
      'Estado',
    ],
    for (final r in results)
      [
        r.studentName,
        r.studentEmail,
        r.category,
        r.quizTitle,
        r.score,
        r.total,
        r.percentage.toStringAsFixed(2),
        r.level,
        r.createdAt == null ? '' : df.format(r.createdAt!),
        'Realizada',
      ],
    for (final p in pending)
      [p.name, p.email, p.category, quizTitle, '', '', '', '', '', 'Pendiente'],
  ];
  final csv = rows.map((r) => r.map(_esc).join(',')).join('\n');
  final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
  final safe = name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  downloadTextFile('${safe}_$stamp.csv', csv);
}
