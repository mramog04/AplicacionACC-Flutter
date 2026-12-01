import 'dart:math';

import 'gaze_config.dart';
import '../preferencias.dart';

/// Distancia aproximada a la cámara (cm) a partir de los píxeles que separan
/// las comisuras externas de los ojos en una imagen de [anchoImagenPx].
double? estimarDistanciaCm({
  required double separacionOjosPx,
  required double anchoImagenPx,
}) {
  if (separacionOjosPx <= 0 || anchoImagenPx <= 0) return null;
  final focal =
      anchoImagenPx / 2 / tan(GazeConfig.anguloCamaraGrados / 2 * pi / 180);
  return GazeConfig.anchoOjosCm * focal / separacionOjosPx;
}

enum EstadoDistancia {
  sinCara(
    'No se ve tu cara. Ponte de frente a la cámara y con luz.',
    'Your face cannot be seen. Face the camera, with good light.',
  ),
  cerca(
    'Estás demasiado cerca: aléjate un poco.',
    'You are too close: move back a little.',
  ),
  bien('Distancia correcta.', 'Correct distance.'),
  lejos(
    'Estás demasiado lejos: acércate un poco.',
    'You are too far: move a little closer.',
  );

  const EstadoDistancia(this._es, this._en);
  final String _es;
  final String _en;

  String get texto => tr(_es, _en);

  static EstadoDistancia de(double? cm) => switch (cm) {
    null => sinCara,
    < GazeConfig.distanciaMinCm => cerca,
    > GazeConfig.distanciaMaxCm => lejos,
    _ => bien,
  };
}
