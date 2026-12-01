import 'dart:async';

import 'package:flutter/painting.dart';

import '../preferencias.dart';
import 'gaze_source.dart';

/// Versión para plataformas que no son web: MediaPipe no está disponible.
class MediaPipeGazeSource
    implements GazeSource, FuentePausable, FuenteCalibrable {
  @override
  String get nombre => 'Cámara (MediaPipe)';

  @override
  Stream<Offset> get muestras => const Stream.empty();

  @override
  Future<void> iniciar() async => throw FuenteNoDisponible(
    tr(
      'La cámara solo funciona en la versión web.',
      'The camera only works in the web version.',
    ),
  );

  @override
  Future<void> detener() async {}

  @override
  Stream<double?> get aperturas => const Stream.empty();

  @override
  double? get distanciaCm => null;

  @override
  void pausar(bool pausada) {}

  @override
  String? exportarCalibracion() => null;

  @override
  bool importarCalibracion(String datos) => false;

  @override
  void empezarCalibracion() {}

  @override
  void registrarCalibracion(Offset posicion) {}
}
