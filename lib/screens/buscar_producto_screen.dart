import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/almacen.dart';
import '../data/datos_ejemplo.dart';
import '../gaze/gaze_settings.dart';
import '../gaze/gaze_target.dart';
import '../router.dart';
import '../theme.dart';
import '../widgets/avisos.dart';
import '../widgets/controles.dart';
import '../widgets/pantalla_base.dart';

/// 5. Buscar producto: campo de búsqueda, secciones y resultados (filtrado
/// simple por nombre o marca, y por sección, sobre el catálogo de ejemplo).
///
/// Las secciones (icono y texto) permiten encontrar un producto sin
/// escribir: con la mirada no se puede teclear.
///
/// Si se elige un producto que ya está en la lista, se avisa y se abre su
/// ficha para cambiar las unidades, en lugar de duplicarlo.
class BuscarProductoScreen extends StatefulWidget {
  const BuscarProductoScreen({super.key, required this.idLista});

  final String idLista;

  @override
  State<BuscarProductoScreen> createState() => _BuscarProductoScreenState();
}

class _BuscarProductoScreenState extends State<BuscarProductoScreen> {
  String _consulta = '';

  /// Sección elegida, o null para todas.
  Categoria? _categoria;

  void _elegir(Producto p) {
    if (almacen.linea(widget.idLista, p.id) != null) {
      mostrarAviso(
        context,
        '«${p.nombre}» ya está en la lista. Puedes cambiar sus unidades.',
        tipo: TipoAviso.informacion,
      );
    }
    // push para que «Atrás» en el detalle vuelva a la búsqueda.
    context.push(Rutas.producto(widget.idLista, p.id));
  }

  @override
  Widget build(BuildContext context) {
    final q = _consulta.trim().toLowerCase();
    final resultados = productosEjemplo
        .where(
          (p) =>
              (_categoria == null || p.categoria == _categoria) &&
              (p.nombre.toLowerCase().contains(q) ||
                  p.marca.toLowerCase().contains(q)),
        )
        .toList();
    final n = resultados.length;
    final textoResultados =
        '${n == 1 ? '1 resultado' : '$n resultados'}'
        '${_categoria == null ? '' : ' en ${_categoria!.nombre}'}';

    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) => PantallaBase(
        titulo: 'Buscar producto',
        botonIzquierdo: BotonAtras(alternativa: Rutas.lista(widget.idLista)),
        contenido: [
          CampoTexto(
            etiqueta: 'Buscar producto',
            pista: 'Nombre o marca',
            iconoPrefijo: Icons.search,
            autofocus: true,
            accionTeclado: TextInputAction.search,
            alCambiar: (v) => setState(() => _consulta = v),
          ),
          // Se anuncia al cambiar (no al abrir la pantalla).
          RegionViva(
            mensaje: textoResultados,
            anunciarAlAparecer: false,
            child: Text(
              textoResultados,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          _Secciones(
            elegida: _categoria,
            alElegir: (c) => setState(() => _categoria = c),
          ),
          if (n == 0)
            Text(
              _consulta.trim().isEmpty
                  ? 'No hay productos en esta sección.'
                  : 'No hay productos que coincidan con «$_consulta»'
                        '${_categoria == null ? '' : ' en ${_categoria!.nombre}'}.',
            ),
          for (final p in resultados) _resultado(p),
        ],
      ),
    );
  }

  Widget _resultado(Producto p) {
    final linea = almacen.linea(widget.idLista, p.id);
    final enLista = linea == null
        ? ''
        : '. Ya en tu lista: ${contarUnidades(linea.unidades)}';
    return BotonFila(
      titulo: p.nombre,
      imagen: p.imagen,
      subtitulo: '${p.marca}, ${p.formato}$enLista',
      extra: formatearPrecio(p.precio),
      alPulsar: () => _elegir(p),
    );
  }
}

/// Botones de sección con icono y texto. El elegido se marca con relleno y
/// un tic (no solo con el color) y el lector lo anuncia como seleccionado;
/// pulsarlo otra vez, o «Todas», quita el filtro.
class _Secciones extends StatelessWidget implements ControlDeMirada {
  const _Secciones({required this.elegida, required this.alElegir});

  final Categoria? elegida;
  final ValueChanged<Categoria?> alElegir;

  static const _iconos = {
    Categoria.lacteosHuevos: Icons.egg_outlined,
    Categoria.panaderia: Icons.bakery_dining_outlined,
    Categoria.frutaVerdura: Icons.eco_outlined,
    Categoria.despensa: Icons.kitchen_outlined,
    Categoria.bebidas: Icons.local_bar_outlined,
  };

  Widget _boton(String texto, IconData icono, bool marcada, VoidCallback f) {
    // MergeSemantics: «seleccionada» va en el mismo nodo que el botón.
    return MergeSemantics(
      child: Semantics(
        selected: marcada,
        child: GazeTarget(
          etiqueta: texto,
          alActivar: f,
          child: marcada
              ? FilledButton.icon(
                  onPressed: f,
                  icon: const Icon(Icons.check),
                  label: Text(texto),
                )
              : OutlinedButton.icon(
                  onPressed: f,
                  icon: Icon(icono),
                  label: Text(texto),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Subtitulo('Secciones'),
        const SizedBox(height: AppSizes.separacion),
        ListenableBuilder(
          listenable: mirada,
          builder: (context, _) => Wrap(
            spacing: mirada.separacionBotones,
            runSpacing: mirada.separacionBotones,
            children: [
              _boton(
                'Todas',
                Icons.apps,
                elegida == null,
                () => alElegir(null),
              ),
              for (final c in Categoria.values)
                _boton(
                  c.nombre,
                  _iconos[c]!,
                  elegida == c,
                  () => alElegir(elegida == c ? null : c),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
