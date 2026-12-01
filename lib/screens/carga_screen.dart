import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router.dart';
import '../preferencias.dart';
import '../theme.dart';
import '../widgets/controles.dart';
import '../widgets/pantalla_base.dart';

/// 1. Carga: círculo de carga alrededor del logotipo. Al tocar en cualquier
/// parte (o pulsar Intro/Espacio con el teclado) se va a Mis listas.
class CargaScreen extends StatelessWidget {
  const CargaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Si el sistema pide reducir animaciones, el círculo se muestra quieto.
    final sinAnimaciones = MediaQuery.of(context).disableAnimations;
    void continuar() => context.go(Rutas.misListas);

    return Scaffold(
      body: Stack(
        children: [
          // Toda la pantalla es un único botón.
          Positioned.fill(
            child: Semantics(
              button: true,
              label: tr('Continuar a Mis listas', 'Continue to My lists'),
              excludeSemantics: true,
              // Sin relleno de foco: con teclado se ve el contorno de 3 px.
              child: AnilloFoco(
                child: InkWell(
                  focusColor: Colors.transparent,
                  onTap: continuar,
                ),
              ),
            ),
          ),
          // El contenido se puede desplazar (con el texto muy grande o en
          // horizontal puede no caber) y tocarlo también continúa. El
          // GestureDetector se excluye de la semántica: el botón ya es el de
          // debajo y no debe aparecer dos veces.
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSizes.margen),
                child: GestureDetector(
                  onTap: continuar,
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TituloPantalla(
                        tr('Lista de la compra', 'Shopping list'),
                        centrado: true,
                      ),
                      const SizedBox(height: 32),
                      SizedBox.square(
                        dimension: 180,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox.expand(
                              child: CircularProgressIndicator(
                                value: sinAnimaciones ? 1 : null,
                                strokeWidth: 6,
                                semanticsLabel: tr('Cargando', 'Loading'),
                              ),
                            ),
                            const Icon(
                              Icons.shopping_basket,
                              size: 80,
                              color: AppColors.acento,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        tr(
                          'Toca la pantalla para continuar',
                          'Tap the screen to continue',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
