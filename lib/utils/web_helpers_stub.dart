/// Implementación vacía para plataformas que no son web.
void downloadTextFile(String filename, String content,
    {String mime = 'text/csv'}) {
  throw UnsupportedError('La descarga de archivos solo está disponible en web.');
}

void clearUrlQuery() {}

void openUrl(String url) {}
