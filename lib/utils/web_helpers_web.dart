import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Descarga un archivo de texto (CSV) en el navegador.
/// Se agrega BOM para que Excel respete tildes y ñ.
void downloadTextFile(String filename, String content,
    {String mime = 'text/csv'}) {
  final bytes = utf8.encode('\uFEFF$content');
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: '$mime;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename
    ..style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}

/// Quita parámetros como ?recovery=1&code=... de la barra de direcciones.
void clearUrlQuery() {
  final loc = web.window.location;
  final clean = '${loc.origin}${loc.pathname}${loc.hash}';
  web.window.history.replaceState(null, '', clean);
}

/// Abre un enlace en una pestaña nueva.
void openUrl(String url) {
  final u = url.startsWith('http') ? url : 'https://$url';
  web.window.open(u, '_blank');
}
