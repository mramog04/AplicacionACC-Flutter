// Estado del modo mirada con una cámara simulada (sin navegador): espera del
// permiso, permiso tardío tras cambiar de idea, y fallo con motivo.

import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:lista_compra/gaze/gaze_correction.dart';
import 'package:lista_compra/gaze/gaze_settings.dart';
import 'package:lista_compra/gaze/gaze_source.dart';

/// Cámara cuyo arranque termina cuando la prueba quiere (como el permiso
/// del navegador, que espera a que el usuario conteste).
class CamaraSimulada implements GazeSource {
  Completer<void> permiso = Completer<void>();
  bool encendida = false;
  int arranques = 0;

  @override
  String get nombre => 'Cámara simulada';

  @override
  Stream<Offset> get muestras => const Stream.empty();

  @override
  Future<void> iniciar() async {
    arranques++;
    await permiso.future;
    encendida = true;
  }

  @override
  Future<void> detener() async => encendida = false;

  @override
  Stream<double?> get aperturas => ojos.stream;
  final ojos = StreamController<double?>.broadcast(sync: true);
  @override
  double? distanciaCm;
  @override
  void empezarCalibracion() {}

  @override
  void registrarCalibracion(Offset posicion) {}
}

void main() {
  late CamaraSimulada camara;
  late GazeSettings ajustes;

  setUp(() {
    camara = CamaraSimulada();
    ajustes = GazeSettings(disponible: true, camara: camara);
  });

  tearDown(() => ajustes.activar(false));

  test('Desactivado por defecto', () {
    expect(GazeSettings().activo, isFalse);
  });

  test('Mientras se espera el permiso se usa el ratón y se indica', () async {
    await ajustes.activar(true);
    final pedida = ajustes.usarFuente(FuenteMirada.camara);
    await Future<void>.delayed(Duration.zero);
    expect(ajustes.esperandoCamara, isTrue);
    expect(ajustes.fuente, FuenteMirada.raton);

    camara.permiso.complete();
    await pedida;
    expect(ajustes.esperandoCamara, isFalse);
    expect(ajustes.fuente, FuenteMirada.camara);
    expect(camara.encendida, isTrue);
  });

  test('Si se vuelve al ratón antes del permiso, la cámara se apaga', () async {
    await ajustes.activar(true);
    final pedida = ajustes.usarFuente(FuenteMirada.camara);
    await Future<void>.delayed(Duration.zero);
    await ajustes.usarFuente(FuenteMirada.raton);
    expect(ajustes.esperandoCamara, isFalse);

    camara.permiso.complete(); // el usuario concede el permiso tarde
    await pedida;
    expect(camara.encendida, isFalse);
    expect(ajustes.fuente, FuenteMirada.raton);
  });

  test('Si la cámara falla, se queda el ratón y se guarda el motivo', () async {
    await ajustes.activar(true);
    final pedida = ajustes.usarFuente(FuenteMirada.camara);
    camara.permiso.completeError(FuenteNoDisponible('Permiso denegado.'));
    await pedida;
    expect(ajustes.fuente, FuenteMirada.raton);
    expect(ajustes.motivoSinCamara, 'Permiso denegado.');
    expect(ajustes.esperandoCamara, isFalse);
  });

  test('Al desactivar el modo se apaga la cámara', () async {
    camara.permiso.complete();
    await ajustes.activar(true);
    await ajustes.usarFuente(FuenteMirada.camara);
    expect(camara.encendida, isTrue);
    await ajustes.activar(false);
    expect(camara.encendida, isFalse);
  });

  test('Pedir la cámara dos veces solo la arranca una', () async {
    await ajustes.activar(true);
    final una = ajustes.usarFuente(FuenteMirada.camara);
    await Future<void>.delayed(Duration.zero);
    final otra = ajustes.usarFuente(FuenteMirada.camara);
    camara.permiso.complete();
    await Future.wait([una, otra]);
    expect(camara.arranques, 1);
    expect(ajustes.fuente, FuenteMirada.camara);
  });

  test('Sin el foco de la página la mirada no pulsa nada y la cámara no '
      'procesa', () async {
    final pausable = CamaraPausable()..permiso.complete();
    ajustes = GazeSettings(disponible: true, camara: pausable);
    await ajustes.activar(true);
    await ajustes.usarFuente(FuenteMirada.camara);
    expect(ajustes.controlador.pausado, isFalse);
    expect(pausable.pausada, isFalse);

    ajustes.cambiarFoco(conFoco: false);
    expect(ajustes.sinFoco, isTrue);
    expect(ajustes.controlador.pausado, isTrue);
    expect(pausable.pausada, isTrue);
    // Los ojos tampoco cuentan: ni cerrarlos ni parpadear hace nada.
    for (var i = 0; i < 30; i++) {
      pausable.ojos.add(0.3);
    }
    for (var i = 0; i < 30; i++) {
      pausable.ojos.add(0.05);
    }
    expect(ajustes.ojosCerrados.value, isFalse);

    ajustes.cambiarFoco(conFoco: true);
    expect(ajustes.sinFoco, isFalse);
    expect(ajustes.controlador.pausado, isFalse);
    expect(pausable.pausada, isFalse);
  });

  group('Calibración guardada en el navegador', () {
    late AlmacenEnMemoria guardado;
    late CamaraCalibrable cam;

    Future<GazeSettings> conCamara(Size pantalla) async {
      cam = CamaraCalibrable()..permiso.complete();
      final a = GazeSettings(disponible: true, camara: cam, almacen: guardado)
        ..pantalla = pantalla;
      await a.activar(true);
      await a.usarFuente(FuenteMirada.camara);
      addTearDown(() => a.activar(false));
      return a;
    }

    setUp(() => guardado = AlmacenEnMemoria());

    test('Se guarda al calibrar y se recupera con el mismo tamaño', () async {
      final a = await conCamara(const Size(1536, 864));
      expect(a.hayCalibracionGuardada, isFalse);
      cam.modelo = '{"modelo":1}';
      a
        ..correccion = const CorreccionMirada(ax: 1.2, bx: -30, ay: 1.1, by: 5)
        ..distanciaCalibrada = 60
        ..gestos.detector.umbral = 0.15
        ..guardarCalibracion();
      expect(a.hayCalibracionGuardada, isTrue);

      // Otra sesión: se recupera todo.
      final b = await conCamara(const Size(1536, 864));
      expect(b.calibracionRecuperada, isTrue);
      expect(cam.modelo, '{"modelo":1}');
      expect(b.correccion.valores, [1.2, -30, 1.1, 5]);
      expect(b.distanciaCalibrada, 60);
      expect(b.gestos.detector.umbral, 0.15);
    });

    test('Con otro tamaño de ventana no se usa', () async {
      final a = await conCamara(const Size(1536, 864));
      cam.modelo = 'm';
      a.guardarCalibracion();
      final b = await conCamara(const Size(1280, 720));
      expect(b.calibracionRecuperada, isFalse);
      expect(cam.modelo, isNull);
      expect(b.correccion.valores, CorreccionMirada.identidad.valores);
    });

    test('Sin calibración no se guarda nada, y se puede olvidar', () async {
      final a = await conCamara(const Size(800, 600));
      a.guardarCalibracion(); // la cámara aún no tiene modelo
      expect(a.hayCalibracionGuardada, isFalse);
      cam.modelo = 'm';
      a.guardarCalibracion();
      expect(a.hayCalibracionGuardada, isTrue);
      a.olvidarCalibracion();
      expect(a.hayCalibracionGuardada, isFalse);
      expect(guardado.datos, isEmpty);
    });

    test('Un guardado dañado se ignora', () async {
      guardado.datos['lista_compra.mirada.calibracion'] = '{no es json';
      final b = await conCamara(const Size(800, 600));
      expect(b.calibracionRecuperada, isFalse);
    });
  });
}

class CamaraPausable extends CamaraSimulada implements FuentePausable {
  bool pausada = false;

  @override
  void pausar(bool pausada) => this.pausada = pausada;
}

class AlmacenEnMemoria extends AlmacenClaveValor {
  final datos = <String, String>{};
  @override
  String? leer(String clave) => datos[clave];
  @override
  void guardar(String clave, String valor) => datos[clave] = valor;
  @override
  void borrar(String clave) => datos.remove(clave);
}

class CamaraCalibrable extends CamaraSimulada implements FuenteCalibrable {
  String? modelo;
  @override
  String? exportarCalibracion() => modelo;
  @override
  bool importarCalibracion(String datos) {
    modelo = datos;
    return true;
  }
}
