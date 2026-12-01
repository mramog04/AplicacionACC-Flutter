import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/almacen.dart';
import '../data/datos_ejemplo.dart';
import '../gaze/gaze_target.dart';
import '../preferencias.dart';
import '../router.dart';
import '../theme.dart';
import '../widgets/avisos.dart';
import '../widgets/controles.dart';
import '../widgets/pantalla_base.dart';

/// 2. Mis listas: listas guardadas en memoria, «Ajustes» arriba a la derecha
/// y botón cuadrado «Añadir lista» abajo a la derecha.
class MisListasScreen extends StatelessWidget {
  const MisListasScreen({super.key});

  static const double _ladoBotonAnadir = 104;

  @override
  Widget build(BuildContext context) {
    // El botón flotante crece con el texto; se reserva su alto aproximado al
    // final de la lista para que no tape la última fila.
    final escala = MediaQuery.textScalerOf(context).scale(1);
    final altoBoton = 12 * 2 + 32 + 4 + 2 * AppSizes.textoBase * 1.4 * escala;
    final huecoFinal =
        (altoBoton > _ladoBotonAnadir ? altoBoton : _ladoBotonAnadir) +
        2 * AppSizes.margen;

    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        final listas = almacen.listas;
        return PantallaBase(
          titulo: tr('Mis listas', 'My lists'),
          botonDerecho: GazeTarget(
            etiqueta: tr('Ajustes', 'Settings'),
            alActivar: () => context.push(Rutas.ajustes),
            child: OutlinedButton.icon(
              onPressed: () => context.push(Rutas.ajustes),
              icon: const Icon(Icons.settings),
              label: Text(tr('Ajustes', 'Settings')),
            ),
          ),
          margenInferior: huecoFinal,
          contenido: [
            if (almacen.ultimaBorrada case final borrada?)
              _AvisoBorrada(lista: borrada),
            if (listas.isEmpty)
              Text(
                tr(
                  'Aún no tienes listas. Usa «Añadir lista» para crear una.',
                  'You have no lists yet. Use “Add list” to create one.',
                ),
              ),
            for (final lista in listas)
              BotonFila(
                titulo: lista.nombre,
                subtitulo: contarProductos(lista.lineas.length),
                extra: formatearPrecio(lista.total),
                alPulsar: () => context.go(Rutas.lista(lista.id)),
              ),
          ],
          botonFlotante: _botonAnadir(context),
        );
      },
    );
  }

  Widget _botonAnadir(BuildContext context) {
    return GazeTarget(
      etiqueta: tr('Añadir lista', 'Add list'),
      alActivar: () => context.go(Rutas.nuevaLista),
      child: FilledButton(
        onPressed: () => context.go(Rutas.nuevaLista),
        style: FilledButton.styleFrom(
          minimumSize: const Size.square(_ladoBotonAnadir),
          padding: const EdgeInsets.all(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add, size: 32),
            const SizedBox(height: 4),
            Text(tr('Añadir lista', 'Add list'), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Aviso de lista borrada con «Deshacer». No desaparece solo (sin límite de
/// tiempo): se quita al deshacer o con el siguiente cambio. Es un control
/// más, así que con el modo mirada queda separado de las filas.
class _AvisoBorrada extends StatelessWidget implements ControlDeMirada {
  const _AvisoBorrada({required this.lista});

  final ListaCompra lista;

  void _deshacer(BuildContext context) {
    final recuperada = almacen.deshacerBorrado();
    if (recuperada != null) {
      mostrarAviso(
        context,
        tr(
          'Lista «${recuperada.nombre}» recuperada.',
          'List “${recuperada.nombre}” restored.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final texto = tr(
      'Lista «${lista.nombre}» borrada.',
      'List “${lista.nombre}” deleted.',
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: AppColors.bordeControles,
          width: AppSizes.bordeControl,
        ),
        borderRadius: BorderRadius.circular(AppSizes.radio),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: AppSizes.margen,
          runSpacing: AppSizes.separacion,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RegionViva(
              mensaje: texto,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.delete_outline),
                  const SizedBox(width: AppSizes.separacion),
                  Flexible(child: Text(texto)),
                ],
              ),
            ),
            GazeTarget(
              etiqueta: tr('Deshacer', 'Undo'),
              alActivar: () => _deshacer(context),
              child: OutlinedButton.icon(
                onPressed: () => _deshacer(context),
                icon: const Icon(Icons.undo),
                label: Text(tr('Deshacer', 'Undo')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
