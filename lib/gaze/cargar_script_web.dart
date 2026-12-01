import 'dart:async';
import 'dart:js_interop';

// Carga un script de la web si no lo ha cargado ya web/index.html (p. ej.
// porque el navegador conserva un index.html antiguo en caché).

@JS('document.createElement')
external _Script _crear(String etiqueta);

@JS('document.head.appendChild')
external void _anadir(_Script nodo);

extension type _Script._(JSObject _) implements JSObject {
  external set src(String valor);
  external set onload(JSFunction f);
  external set onerror(JSFunction f);
}

/// Añade `<script src="[ruta]">` y espera a que cargue. Devuelve false si
/// falla.
Future<bool> cargarScript(String ruta) {
  final hecho = Completer<bool>();
  final s = _crear('script')
    ..onload = (() => hecho.complete(true)).toJS
    ..onerror = (() => hecho.complete(false)).toJS
    // Con la fecha, para no recibir la versión antigua de la caché.
    ..src = '$ruta?v=${DateTime.now().millisecondsSinceEpoch}';
  _anadir(s);
  return hecho.future;
}
