// Ajustes de idioma y tamaño de texto: se aplican al momento a toda la app
// y no se pierde la navegación al cambiarlos.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lista_compra/preferencias.dart';
import 'package:lista_compra/router.dart';

import 'helpers.dart';

/// Hace visible [f] y lo toca.
Future<void> tocar(WidgetTester tester, Finder f) async {
  await tester.tap(await mostrar(tester, f));
  await asentar(tester);
}

void main() {
  tearDown(preferencias.reiniciar);

  testWidgets('Cambiar a inglés traduce la app sin perder la navegación', (
    tester,
  ) async {
    await arrancar(tester);
    await tocar(tester, find.text('Ajustes'));
    await tocar(tester, find.text('English'));
    await asentar(tester);

    // La pantalla actual ya está en inglés…
    expect(find.bySemanticsLabel('Settings'), findsWidgets);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Extra large (200%)'), findsOneWidget);

    // …y «Atrás» vuelve a Mis listas, también en inglés.
    await tocar(tester, find.text('Back'));
    await asentar(tester);
    expect(find.text('My lists'), findsOneWidget);
    expect(find.text('Add list'), findsOneWidget);
    expect(find.textContaining('products'), findsWidgets);

    // El catálogo también: nombre, formato y precio.
    appRouter.go(Rutas.producto('2', 'p5'));
    await asentar(tester);
    expect(find.text('Extra virgin olive oil'), findsWidgets);
    expect(find.text('1 litre bottle'), findsOneWidget);
    expect(find.text('€8.90'), findsOneWidget);
    expect(find.text('Add to the list'), findsOneWidget);

    // Y de vuelta a español.
    preferencias.idioma = Idioma.es;
    await asentar(tester);
    expect(find.text('Aceite de oliva virgen extra'), findsWidgets);
    expect(find.text('8,90 €'), findsOneWidget);
  });

  testWidgets('«Muy grande (200 %)» escala el texto ×2 en toda la app', (
    tester,
  ) async {
    await arrancar(tester, ruta: Rutas.ajustes);
    final antes = tester.getSize(find.text('Idioma')).height;

    await tocar(tester, find.text('Muy grande (200 %)'));
    await asentar(tester);
    final contexto = tester.element(find.text('Idioma'));
    expect(MediaQuery.textScalerOf(contexto).scale(1), 2);
    expect(tester.getSize(find.text('Idioma')).height, closeTo(antes * 2, 1));

    // Se mantiene en otras pantallas.
    appRouter.go(Rutas.misListas);
    await asentar(tester);
    final enListas = tester.element(find.text('Mis listas'));
    expect(MediaQuery.textScalerOf(enListas).scale(1), 2);

    // «Según el sistema» vuelve a la escala del sistema.
    preferencias.tamano = TamanoTexto.sistema;
    await asentar(tester);
    expect(
      MediaQuery.textScalerOf(tester.element(find.text('Mis listas'))).scale(1),
      1,
    );
  });

  testWidgets('«Grande» fija 150 % aunque el sistema use otra escala', (
    tester,
  ) async {
    await arrancar(tester, ruta: Rutas.ajustes, escala: 3);
    await tocar(tester, find.text('Grande (150 %)'));
    await asentar(tester);
    final contexto = tester.element(find.text('Idioma'));
    expect(MediaQuery.textScalerOf(contexto).scale(1), 1.5);
  });

  test('El locale conserva la región del sistema (voz del lector)', () {
    const sistema = [Locale('es', 'MX'), Locale('en', 'US')];
    expect(preferencias.localeConRegion(sistema), const Locale('es', 'MX'));
    preferencias.idioma = Idioma.en;
    expect(preferencias.localeConRegion(sistema), const Locale('en', 'US'));
    expect(
      preferencias.localeConRegion(const [Locale('fr', 'FR')]),
      const Locale('en'),
    );
  });

  testWidgets('La app usa el locale del sistema con su región', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('es', 'MX')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await arrancar(tester);
    final contexto = tester.element(find.text('Mis listas'));
    expect(Localizations.localeOf(contexto), const Locale('es', 'MX'));
  });
}
