import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/almacen.dart';
import '../data/datos_ejemplo.dart';
import '../gaze/gaze_config.dart';
import '../gaze/gaze_settings.dart';
import '../gaze/gaze_target.dart';
import '../preferencias.dart';
import '../router.dart';
import '../theme.dart';
import '../widgets/avisos.dart';
import '../widgets/controles.dart';
import '../widgets/imagen_producto.dart';
import '../widgets/pantalla_base.dart';

/// 6. Detalle de producto: información y selector de unidades.
///
/// Arriba, la ilustración y los datos en dos columnas (en una tabla con las
/// etiquetas alineadas); debajo, separado por una línea, el selector de
/// unidades centrado. Con el modo mirada, «−» y «+» son grandes y quedan
/// lejos entre sí y de los demás botones.
///
/// - Si el producto no está en la lista: «Añadir a la lista».
/// - Si ya está: muestra sus unidades actuales y «Guardar unidades».
/// En ambos casos vuelve a la lista con un aviso.
class DetalleProductoScreen extends StatefulWidget {
  const DetalleProductoScreen({
    super.key,
    required this.idLista,
    required this.idProducto,
  });

  final String idLista;
  final String idProducto;

  @override
  State<DetalleProductoScreen> createState() => _DetalleProductoScreenState();
}

class _DetalleProductoScreenState extends State<DetalleProductoScreen> {
  late final LineaLista? _linea = almacen.linea(
    widget.idLista,
    widget.idProducto,
  );
  late int _unidades = _linea?.unidades ?? 1;

  /// Sin el modo mirada, «−» y «+» algo mayores que el mínimo y separados
  /// del valor, para no pulsar uno por otro.
  static const double _ladoUnidades = 56;
  static const double _separacionUnidades = 32;

  bool get _enLista => _linea != null;

  void _confirmar(Producto p) {
    final texto = tr(
      '${contarUnidades(_unidades)} de ${p.nombre}',
      '${contarUnidades(_unidades)} of ${p.nombre}',
    );
    if (_enLista) {
      almacen.fijarUnidades(widget.idLista, p.id, _unidades);
      mostrarAviso(context, tr('Guardado: $texto.', 'Saved: $texto.'));
    } else {
      almacen.anadirProducto(widget.idLista, p, _unidades);
      mostrarAviso(
        context,
        tr('Añadido a la lista: $texto.', 'Added to the list: $texto.'),
      );
    }
    context.go(Rutas.lista(widget.idLista));
  }

  Widget _selector({
    double lado = AppSizes.minControl,
    double separacion = AppSizes.separacion,
    bool centrado = false,
  }) => SelectorUnidades(
    valor: _unidades,
    alCambiar: (v) => setState(() => _unidades = v),
    separacion: separacion,
    tamanoBoton: lado,
    centrado: centrado,
  );

  @override
  Widget build(BuildContext context) {
    final producto = buscarProducto(widget.idProducto);
    final lista = almacen.lista(widget.idLista);
    final atras = BotonAtras(alternativa: Rutas.lista(widget.idLista));

    if (producto == null || lista == null) {
      return PantallaBase(
        titulo: producto == null
            ? tr('Producto no encontrado', 'Product not found')
            : tr('Lista no encontrada', 'List not found'),
        botonIzquierdo: atras,
        contenido: [
          Text(
            tr(
              'No existe ese producto o esa lista.',
              'That product or list does not exist.',
            ),
          ),
        ],
      );
    }

    final textos = Theme.of(context).textTheme;
    final subtotal = formatearPrecio(producto.precio * _unidades);
    return PantallaBase(
      titulo: producto.nombre,
      botonIzquierdo: atras,
      separacion: 0,
      contenido: [
        if (_enLista) ...[
          Row(
            children: [
              const Icon(Icons.info_outline),
              const SizedBox(width: AppSizes.separacion),
              Expanded(
                child: Text(
                  tr(
                    'Ya está en «${lista.nombre}» con '
                        '${contarUnidades(_linea!.unidades)}.',
                    'Already in “${lista.nombre}” with '
                        '${contarUnidades(_linea.unidades)}.',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.margen),
        ],
        // Escucha el modo mirada: cambia la disposición (ver _Cabecera).
        ListenableBuilder(
          listenable: mirada,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Cabecera(producto: producto, mirada: mirada.activo),
              // Línea entre los datos y las unidades. Con el modo mirada en
              // una pantalla estrecha se quita: cada píxel de alto cuenta para
              // que no haga falta la columna «Subir»/«Bajar», que le quita
              // ancho a «−» y «+».
              if (mirada.activo && MediaQuery.sizeOf(context).width < 600)
                const SizedBox(height: AppSizes.margen)
              else ...[
                const SizedBox(height: AppSizes.margen),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.bordeSuave,
                ),
                const SizedBox(height: AppSizes.margen),
              ],
            ],
          ),
        ),
        Center(child: Subtitulo(tr('Unidades', 'Units'))),
        const SizedBox(height: AppSizes.separacion),
        // Con el modo mirada: centrado, botones más grandes y tan separados
        // como permita el ancho.
        ListenableBuilder(
          listenable: mirada,
          builder: (context, _) => LayoutBuilder(
            builder: (context, zona) {
              if (!mirada.activo) {
                return Center(
                  child: _selector(
                    lado: _ladoUnidades,
                    separacion: _separacionUnidades,
                    centrado: true,
                  ),
                );
              }
              final lado = zona.maxWidth >= 600
                  ? GazeConfig.ladoUnidadesMirada
                  : GazeConfig.ladoMinimoMirada;
              final libre = zona.maxWidth - 2 * lado - AppSizes.minControl;
              return Center(
                child: _selector(
                  lado: lado,
                  centrado: true,
                  separacion: (libre / 2).clamp(
                    GazeConfig.separacionMirada,
                    GazeConfig.separacionUnidadesMirada,
                  ),
                ),
              );
            },
          ),
        ),
        if (_unidades == 1) ...[
          const SizedBox(height: 4),
          // Explica con texto por qué «−» está deshabilitado.
          Text(
            tr('Mínimo: 1 unidad.', 'Minimum: 1 unit.'),
            style: textos.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppSizes.separacion),
        // Región viva: al pulsar «−»/«+» el lector anuncia las unidades y
        // el subtotal sin que el foco se mueva del botón.
        RegionViva(
          mensaje: '${contarUnidades(_unidades)}. Subtotal: $subtotal',
          anunciarAlAparecer: false,
          child: Text(
            'Subtotal (${contarUnidades(_unidades)}): $subtotal',
            style: textos.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ),
      ],
      barraInferior: GazeTarget(
        etiqueta: _enLista
            ? tr('Guardar unidades', 'Save units')
            : tr('Añadir a la lista', 'Add to the list'),
        alActivar: () => _confirmar(producto),
        child: FilledButton(
          onPressed: () => _confirmar(producto),
          child: Text(
            _enLista
                ? tr('Guardar unidades', 'Save units')
                : tr('Añadir a la lista', 'Add to the list'),
          ),
        ),
      ),
    );
  }
}

/// Ilustración y datos del producto, en dos columnas si hay ancho.
class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.producto, required this.mirada});

  final Producto producto;

  /// Modo mirada activo.
  final bool mirada;

  @override
  Widget build(BuildContext context) {
    final datos = [
      (tr('Marca', 'Brand'), producto.marca, false),
      (tr('Formato', 'Format'), producto.formato, false),
      (tr('Precio', 'Price'), formatearPrecio(producto.precio), true),
    ];
    final descripcion = (
      tr('Descripción', 'Description'),
      producto.descripcion,
      false,
    );
    final textoGrande = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return LayoutBuilder(
      builder: (context, zona) {
        final ancho = zona.maxWidth;
        // Pantalla ancha: imagen grande y todos los datos a su lado.
        if (ancho >= 600 && !textoGrande) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ImagenProducto(
                imagen: producto.imagen,
                lado: ancho >= 900 ? 200 : 160,
              ),
              const SizedBox(width: 48),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: _TablaDatos([...datos, descripcion]),
                ),
              ),
            ],
          );
        }
        // Estrecha: imagen y datos cortos arriba; la descripción, debajo a
        // todo el ancho. Con el texto muy grande o muy poco ancho (modo
        // mirada en un móvil), cada dato en dos líneas (etiqueta encima) y
        // la imagen encima.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Junto a la imagen, la tabla necesita unos 380 px; con el modo
            // mirada, en una pantalla estrecha se apila (ver más abajo).
            if (textoGrande || ancho < 380 || mirada) ...[
              // Con el modo mirada y poco ancho no se pone: alargaría la
              // pantalla y saldría la columna «Subir»/«Bajar», que deja sin
              // sitio a «−» y «+».
              if (!mirada) ...[
                Center(
                  child: ImagenProducto(imagen: producto.imagen, lado: 120),
                ),
                const SizedBox(height: AppSizes.margen),
              ],
              for (final d in [...datos, descripcion]) _Dato(d),
            ] else ...[
              Row(
                children: [
                  ImagenProducto(imagen: producto.imagen, lado: 120),
                  const SizedBox(width: AppSizes.margen),
                  Expanded(child: _TablaDatos(datos)),
                ],
              ),
              const SizedBox(height: AppSizes.margen),
              _Dato(descripcion),
            ],
          ],
        );
      },
    );
  }
}

/// Datos en dos columnas: etiquetas alineadas a la derecha y valores a la
/// izquierda. Cada fila se lee junta («Marca, Olivar del Sur»).
class _TablaDatos extends StatelessWidget {
  const _TablaDatos(this.filas);

  final List<(String, String, bool)> filas;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (etiqueta, valor, destacado) in filas)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(
                      etiqueta,
                      style: textos.bodySmall,
                      textAlign: TextAlign.end,
                    ),
                  ),
                  const SizedBox(width: AppSizes.margen),
                  Expanded(
                    child: Text(
                      valor,
                      style: destacado ? textos.titleLarge : textos.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Dato «etiqueta: valor», con la etiqueta encima. MergeSemantics hace que
/// se lean juntos como un solo elemento («Marca, Granja del Valle»).
class _Dato extends StatelessWidget {
  const _Dato(this.dato);

  final (String, String, bool) dato;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final (etiqueta, valor, destacado) = dato;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.separacion),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etiqueta, style: textos.bodySmall),
            Text(
              valor,
              style: destacado ? textos.titleLarge : textos.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
