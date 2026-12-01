import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/almacen.dart';
import '../gaze/gaze_target.dart';
import '../preferencias.dart';
import '../router.dart';
import '../widgets/avisos.dart';
import '../widgets/controles.dart';
import '../widgets/pantalla_base.dart';

/// 3. Nueva lista: campo «Nombre de la lista», «Cancelar» arriba y
/// «Crear lista» abajo. Crea la lista en memoria y abre la lista vacía.
class NuevaListaScreen extends StatefulWidget {
  const NuevaListaScreen({super.key});

  @override
  State<NuevaListaScreen> createState() => _NuevaListaScreenState();
}

class _NuevaListaScreenState extends State<NuevaListaScreen> {
  final _nombre = TextEditingController();
  String? _error;

  static String get errorNombreVacio =>
      tr('Escribe un nombre para la lista.', 'Type a name for the list.');

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _crear() {
    final nombre = _nombre.text.trim();
    if (nombre.isEmpty) {
      setState(() => _error = errorNombreVacio);
      // El texto de error del campo ya es una región viva cuando la
      // plataforma no admite anuncios; si los admite, se anuncia aquí. El
      // foco no se mueve: se queda donde lo tenía el usuario.
      anunciar(context, 'Error: $errorNombreVacio');
      return;
    }
    final lista = almacen.crearLista(nombre);
    mostrarAviso(
      context,
      tr('Lista «$nombre» creada.', 'List “$nombre” created.'),
    );
    context.go(Rutas.lista(lista.id));
  }

  @override
  Widget build(BuildContext context) {
    return PantallaBase(
      titulo: tr('Nueva lista', 'New list'),
      botonIzquierdo: BotonAtras(
        alternativa: Rutas.misListas,
        texto: tr('Cancelar', 'Cancel'),
      ),
      separacion: 0,
      contenido: [
        CampoTexto(
          etiqueta: tr('Nombre de la lista', 'List name'),
          pista: tr('Por ejemplo: Compra semanal', 'For example: Weekly shop'),
          controller: _nombre,
          error: _error,
          autofocus: true,
          accionTeclado: TextInputAction.done,
          alCambiar: (_) {
            if (_error != null) setState(() => _error = null);
          },
          alEnviar: (_) => _crear(),
        ),
      ],
      barraInferior: GazeTarget(
        etiqueta: tr('Crear lista', 'Create list'),
        alActivar: _crear,
        child: FilledButton(
          onPressed: _crear,
          child: Text(tr('Crear lista', 'Create list')),
        ),
      ),
    );
  }
}
