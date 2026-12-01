import 'package:flutter/widgets.dart';

import 'gaze/almacen_local_stub.dart'
    if (dart.library.js_interop) 'gaze/almacen_local_web.dart';

/// Idiomas de la interfaz.
enum Idioma {
  es('Español'),
  en('English');

  const Idioma(this.nombre);

  /// Nombre en su propio idioma (así se reconoce aunque no se entienda el
  /// actual).
  final String nombre;
}

/// Tamaño de texto elegido en Ajustes.
enum TamanoTexto {
  sistema(null),
  grande(1.5),
  muyGrande(2.0);

  const TamanoTexto(this.escala);

  /// Escala fija, o null para respetar la del sistema.
  final double? escala;

  String get nombre => switch (this) {
    sistema => tr('Según el sistema', 'System setting'),
    grande => tr('Grande (150 %)', 'Large (150%)'),
    muyGrande => tr('Muy grande (200 %)', 'Extra large (200%)'),
  };
}

/// Idioma y tamaño de texto de la app. Se guardan en el navegador (en la
/// versión web) para la próxima vez. La raíz de la app lo escucha.
class Preferencias extends ChangeNotifier {
  Preferencias() {
    _idioma = Idioma.values.asNameMap()[leerLocal(_claveIdioma)] ?? Idioma.es;
    _tamano =
        TamanoTexto.values.asNameMap()[leerLocal(_claveTamano)] ??
        TamanoTexto.sistema;
  }

  static const _claveIdioma = 'lista_compra.idioma';
  static const _claveTamano = 'lista_compra.tamano_texto';

  late Idioma _idioma;
  late TamanoTexto _tamano;

  Idioma get idioma => _idioma;
  set idioma(Idioma v) {
    if (v == _idioma) return;
    _idioma = v;
    guardarLocal(_claveIdioma, v.name);
    notifyListeners();
  }

  TamanoTexto get tamano => _tamano;
  set tamano(TamanoTexto v) {
    if (v == _tamano) return;
    _tamano = v;
    guardarLocal(_claveTamano, v.name);
    notifyListeners();
  }

  Locale get locale => Locale(_idioma.name);

  /// Locale con el que se construye la app: el del sistema si es del mismo
  /// idioma (con su región, p. ej. es-MX), y si no, solo el idioma.
  ///
  /// Importa para el lector de pantalla: en Android, Flutter marca cada
  /// texto con este locale y TalkBack elige la voz según él. Con solo «es»
  /// pasaba a la voz española por defecto del motor de voz en lugar de la
  /// que el usuario tiene elegida para su idioma y región.
  Locale localeConRegion(List<Locale> delSistema) {
    for (final l in delSistema) {
      if (l.languageCode == _idioma.name) return l;
    }
    return locale;
  }

  /// Vuelve a los valores por defecto (lo usan los tests).
  void reiniciar() {
    _idioma = Idioma.es;
    _tamano = TamanoTexto.sistema;
    notifyListeners();
  }
}

/// Única instancia, compartida por toda la app.
final preferencias = Preferencias();

/// Texto en el idioma elegido: `tr('Atrás', 'Back')`.
///
/// Los textos están junto al código que los usa (en vez de en ficheros .arb)
/// porque solo hay dos idiomas y así se lee qué dice cada pantalla. Al
/// cambiar el idioma, la raíz de la app vuelve a construir todos los widgets
/// (ver `main.dart`), también los `const`.
String tr(String es, String en) => preferencias.idioma == Idioma.en ? en : es;
