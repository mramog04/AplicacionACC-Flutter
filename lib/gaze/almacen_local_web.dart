import 'dart:js_interop';

// localStorage del navegador: queda en este navegador y no sale de él.

@JS('localStorage')
external _Almacen? get _almacen;

extension type _Almacen._(JSObject _) implements JSObject {
  external String? getItem(String clave);
  external void setItem(String clave, String valor);
  external void removeItem(String clave);
}

/// Si el navegador no deja usar el almacenamiento (p. ej. bloqueado), se
/// comporta como si no hubiera nada guardado.
String? leerLocal(String clave) {
  try {
    return _almacen?.getItem(clave);
  } catch (_) {
    return null;
  }
}

void guardarLocal(String clave, String valor) {
  try {
    _almacen?.setItem(clave, valor);
  } catch (_) {
    // Sin espacio o bloqueado: no se guarda.
  }
}

void borrarLocal(String clave) {
  try {
    _almacen?.removeItem(clave);
  } catch (_) {}
}
