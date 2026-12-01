import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/painting.dart';

import '../preferencias.dart';
import 'cargar_script_web.dart';
import 'gaze_distance.dart';
import 'gaze_source.dart';

// Enlaces con web/mediapipe_gaze.js (cargado desde web/index.html), que usa
// MediaPipe Face Landmarker. Solo se compila en web.

@JS('mirMediaPipe')
external _MediaPipe? get _mp;

@JS('isSecureContext')
external bool get _contextoSeguro;

extension type _MediaPipe._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> start(JSFunction escuchador);
  external void stop();
  external void pause(bool pausada);
  external String? exportCalibration();
  external bool importCalibration(String datos);
  external void clearCalibration();
  external void recordCalibration(double x, double y);
  external JSNumber? get eyeSeparationPx;
  external JSNumber? get videoWidth;
}

/// Mirada estimada con la cámara web: MediaPipe localiza la cara y los iris y
/// una regresión, entrenada con la calibración, da el punto de la pantalla
/// (idea de EyeTrax). Todo se procesa en el navegador.
class MediaPipeGazeSource
    implements GazeSource, FuentePausable, FuenteCalibrable {
  final _controlador = StreamController<Offset>.broadcast();
  final _ojos = StreamController<double?>.broadcast();
  bool _iniciada = false;
  Future<void>? _arranque;

  @override
  String get nombre => 'Cámara (MediaPipe)';

  @override
  Stream<Offset> get muestras => _controlador.stream;

  @override
  Stream<double?> get aperturas => _ojos.stream;

  @override
  Future<void> iniciar() async {
    if (_iniciada) return;
    await (_arranque ??= _arrancar().whenComplete(() => _arranque = null));
  }

  Future<void> _arrancar() async {
    if (!_contextoSeguro) {
      throw FuenteNoDisponible(
        tr(
          'La cámara solo se puede usar desde https o localhost.',
          'The camera can only be used from https or localhost.',
        ),
      );
    }
    if (_mp == null) await cargarScript('mediapipe_gaze.js');
    final mp = _mp;
    if (mp == null) {
      throw FuenteNoDisponible('No se ha cargado mediapipe_gaze.js.');
    }
    try {
      await mp
          .start(
            ((JSNumber? x, JSNumber? y, JSNumber? apertura) {
              // La apertura, antes: si los ojos están cerrados, la mirada de
              // este mismo fotograma no vale.
              _ojos.add(apertura?.toDartDouble);
              if (x != null && y != null) {
                _controlador.add(Offset(x.toDartDouble, y.toDartDouble));
              }
            }).toJS,
          )
          .toDart;
      _iniciada = true;
    } catch (e) {
      throw FuenteNoDisponible(_motivo('$e'));
    }
  }

  static String _motivo(String error) {
    if (error.contains('NotAllowedError')) {
      return tr('Permiso de cámara denegado.', 'Camera permission denied.');
    }
    if (error.contains('NotFoundError') ||
        error.contains('OverconstrainedError')) {
      return tr(
        'No se ha encontrado una cámara compatible.',
        'No compatible camera was found.',
      );
    }
    if (error.contains('NotReadableError')) {
      return tr(
        'La cámara está ocupada por otra aplicación.',
        'The camera is being used by another application.',
      );
    }
    final corto = error.split('\n').first;
    final detalle = corto.length > 100 ? corto.substring(0, 100) : corto;
    return tr(
      'MediaPipe no ha podido arrancar ($detalle).',
      'MediaPipe could not start ($detalle).',
    );
  }

  @override
  Future<void> detener() async {
    // También si está arrancando: stop() apaga lo que se haya encendido.
    _mp?.stop();
    _iniciada = false;
  }

  @override
  double? get distanciaCm {
    if (!_iniciada) return null;
    final separacion = _mp?.eyeSeparationPx?.toDartDouble;
    final ancho = _mp?.videoWidth?.toDartDouble;
    if (separacion == null || ancho == null) return null;
    return estimarDistanciaCm(
      separacionOjosPx: separacion,
      anchoImagenPx: ancho,
    );
  }

  /// Deja de procesar la imagen (la cámara sigue encendida).
  @override
  void pausar(bool pausada) => _mp?.pause(pausada);

  @override
  String? exportarCalibracion() => _iniciada ? _mp?.exportCalibration() : null;

  @override
  bool importarCalibracion(String datos) =>
      _iniciada && (_mp?.importCalibration(datos) ?? false);

  @override
  void empezarCalibracion() => _mp?.clearCalibration();

  /// Punto de calibración: el usuario mira y hace clic en [posicion].
  @override
  void registrarCalibracion(Offset posicion) {
    if (_iniciada) _mp?.recordCalibration(posicion.dx, posicion.dy);
  }
}
