// Usa la implementación web cuando se compila para navegador.
export 'web_helpers_stub.dart'
    if (dart.library.js_interop) 'web_helpers_web.dart';
