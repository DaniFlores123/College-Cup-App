import 'package:intl/intl.dart';

String fmtDateTime(DateTime? d) =>
    d == null ? '—' : DateFormat("d MMM yyyy, h:mm a", 'es').format(d);

String fmtDate(DateTime? d) =>
    d == null ? '—' : DateFormat("d 'de' MMMM yyyy", 'es').format(d);

String fmtPct(double v) =>
    '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)}%';

String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;
