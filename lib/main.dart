import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'gaze/gaze_target.dart';
import 'preferencias.dart';
import 'router.dart';
import 'theme.dart';

void main() {
  runApp(const ListaCompraApp());
}

class ListaCompraApp extends StatefulWidget {
  const ListaCompraApp({super.key});

  @override
  State<ListaCompraApp> createState() => _ListaCompraAppState();
}

class _ListaCompraAppState extends State<ListaCompraApp> {
  /// Idioma con el que se construyó por última vez.
  Idioma _idioma = preferencias.idioma;

  @override
  void initState() {
    super.initState();
    preferencias.addListener(_alCambiar);
  }

  @override
  void dispose() {
    preferencias.removeListener(_alCambiar);
    super.dispose();
  }

  void _alCambiar() {
    setState(() {});
    if (preferencias.idioma == _idioma) return;
    _idioma = preferencias.idioma;
    // Los textos salen de `tr()`, que no depende del contexto: se vuelven a
    // construir todos los widgets (también los `const`) para que lo lean de
    // nuevo. No se pierde el estado: los elementos son los mismos.
    void reconstruir(Element e) {
      e.markNeedsBuild();
      e.visitChildren(reconstruir);
    }

    (context as Element).visitChildren(reconstruir);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: tr('Lista de la compra', 'Shopping list'),
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: appRouter,
      builder: (context, child) {
        // «Según el sistema» respeta el tamaño de texto del sistema sin
        // límite; «Grande» y «Muy grande» fijan la escala. Siempre se envuelve
        // en MediaQuery (aunque no cambie nada) para que el árbol no cambie
        // de forma y no se pierda el estado al cambiar el ajuste.
        final escala = preferencias.tamano.escala;
        final datos = MediaQuery.of(context);
        return MediaQuery(
          data: escala == null
              ? datos
              : datos.copyWith(textScaler: TextScaler.linear(escala)),
          // Capa del control por mirada (experimental, desactivado por
          // defecto).
          child: CapaMirada(child: child!),
        );
      },
      locale: preferencias.locale,
      // Se conserva la región del sistema (ver Preferencias.localeConRegion).
      localeResolutionCallback: (_, _) => preferencias.localeConRegion(
        WidgetsBinding.instance.platformDispatcher.locales,
      ),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
