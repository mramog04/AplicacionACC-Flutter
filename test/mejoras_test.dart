// Imágenes de producto, ficha con dos columnas, secciones en la búsqueda,
// tiempo de mirada ajustable y aviso «Deshacer» con la mirada.

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lista_compra/gaze/gaze_config.dart';
import 'package:lista_compra/gaze/gaze_settings.dart';
import 'package:lista_compra/router.dart';
import 'package:lista_compra/widgets/imagen_producto.dart';

import 'helpers.dart';

Future<void> conMirada(WidgetTester tester) async {
  addTearDown(() async {
    mirada.tiempoMirada = GazeConfig.dwell;
    await mirada.activar(false);
    mirada.disponible = false;
  });
  mirada.disponible = true;
  await mirada.activar(true);
  await mirada.raton.detener();
  await asentar(tester);
}

void main() {
  testWidgets('La ficha muestra la ilustración, que el lector no lee', (
    tester,
  ) async {
    await arrancar(tester, ruta: Rutas.producto('1', 'p5'));
    tester.view.physicalSize = const Size(1280, 900);
    await asentar(tester);
    expect(find.byType(ImagenProducto), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
    // Los datos se leen de dos en dos («Marca, Olivar del Sur»).
    await nodo(tester, 'Marca\nOlivar del Sur');
    await nodo(tester, 'Precio\n8,90 €');
    // Imagen a la izquierda y datos a la derecha, en la misma franja.
    final imagen = tester.getRect(find.byType(ImagenProducto));
    final marca = tester.getRect(find.text('Olivar del Sur'));
    expect(marca.left, greaterThan(imagen.right));
    expect(marca.top, lessThan(imagen.bottom));
  });

  testWidgets('La lista y la búsqueda muestran miniaturas', (tester) async {
    await arrancar(tester, ruta: Rutas.lista('1'));
    expect(find.byType(ImagenProducto), findsWidgets);
    await tocar(tester, '+ Añadir producto');
    expect(find.byType(ImagenProducto), findsWidgets);
  });

  testWidgets('Las secciones filtran sin escribir y se pueden quitar', (
    tester,
  ) async {
    await arrancar(tester, ruta: Rutas.buscar('1'));
    await nodo(tester, '8 resultados');
    expect(await nodo(tester, 'Todas'), isSemantics(isSelected: true));
    await tocar(tester, 'Lácteos y huevos');
    await nodo(tester, '3 resultados en Lácteos y huevos');
    expect(
      await nodo(tester, 'Lácteos y huevos'),
      isSemantics(isSelected: true),
    );
    expect(await nodo(tester, 'Todas'), isSemantics(isSelected: false));
    expect(find.text('Queso curado'), findsOneWidget);
    expect(find.text('Vino tinto'), findsNothing);
    // Se combina con lo escrito.
    await tester.scrollUntilVisible(
      find.byType(EditableText),
      -100,
      scrollable: cuerpoDesplazable(tester),
    );
    await tester.enterText(find.byType(EditableText), 'leche');
    await asentar(tester);
    await nodo(tester, '1 resultado en Lácteos y huevos');
    await tester.enterText(find.byType(EditableText), '');
    await asentar(tester);
    // Pulsarla otra vez la quita.
    await tocar(tester, 'Lácteos y huevos');
    await nodo(tester, '8 resultados');
  });

  testWidgets('El tiempo de mirada se ajusta con botones', (tester) async {
    await arrancar(tester, ruta: Rutas.ajustes);
    await conMirada(tester);
    await nodo(tester, RegExp('mirándolo durante 1,5 segundos'));
    await tocar(tester, 'Más tiempo');
    expect(mirada.controlador.dwell, const Duration(milliseconds: 2000));
    await nodo(tester, 'Tiempo para pulsar: 2 segundos');
    await nodo(tester, RegExp('mirándolo durante 2 segundos'));
    await tocar(tester, 'Más tiempo');
    await tocar(tester, 'Más tiempo');
    await nodo(tester, 'Tiempo para pulsar: 3 segundos');
    expect(
      await nodo(tester, 'Más tiempo'),
      isSemantics(isEnabled: false),
      reason: 'máximo 3 s',
    );
    for (var i = 0; i < 4; i++) {
      await tocar(tester, 'Menos tiempo');
    }
    await nodo(tester, 'Tiempo para pulsar: 1 segundo');
    expect(await nodo(tester, 'Menos tiempo'), isSemantics(isEnabled: false));
  });

  testWidgets('Con la mirada, − y + quedan lejos del botón de abajo', (
    tester,
  ) async {
    await arrancar(tester, ruta: Rutas.producto('1', 'p5'));
    tester.view.physicalSize = const Size(1536, 864);
    await asentar(tester);
    await conMirada(tester);
    final menos = tester.getCenter(
      await mostrar(tester, find.bySemanticsLabel('Disminuir unidades')),
    );
    final mas = tester.getCenter(find.bySemanticsLabel('Aumentar unidades'));
    final anadir = tester.getCenter(find.bySemanticsLabel('Añadir a la lista'));
    expect(menos.dy, mas.dy, reason: 'en la misma fila');
    expect((menos.dx + mas.dx) / 2, closeTo(1536 / 2, 2), reason: 'centrados');
    expect(anadir.dy - mas.dy, greaterThanOrEqualTo(250));
  });
}
