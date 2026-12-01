import 'package:flutter/foundation.dart';

import 'datos_ejemplo.dart';

/// Estado de la aplicación en memoria (sin backend ni base de datos: se
/// pierde al cerrar la app). Las pantallas lo escuchan con
/// `ListenableBuilder` y se redibujan cuando cambia.
class Almacen extends ChangeNotifier {
  Almacen() {
    reiniciar();
  }

  late List<ListaCompra> _listas;
  late int _siguienteId;

  /// Última lista borrada y su posición, para poder deshacerlo. Se olvida
  /// con el siguiente cambio.
  (ListaCompra, int)? _borrada;
  ListaCompra? get ultimaBorrada => _borrada?.$1;

  List<ListaCompra> get listas => List.unmodifiable(_listas);

  /// Vuelve a las listas de ejemplo (lo usan los tests entre pruebas).
  void reiniciar() {
    _borrada = null;
    _listas = crearListasEjemplo();
    _siguienteId = _listas.length + 1;
    notifyListeners();
  }

  ListaCompra? lista(String id) {
    for (final l in _listas) {
      if (l.id == id) return l;
    }
    return null;
  }

  LineaLista? linea(String idLista, String idProducto) {
    for (final l in lista(idLista)?.lineas ?? const <LineaLista>[]) {
      if (l.producto.id == idProducto) return l;
    }
    return null;
  }

  ListaCompra crearLista(String nombre) {
    _borrada = null;
    final nueva = ListaCompra(
      id: '${_siguienteId++}',
      nombre: nombre,
      lineas: [],
    );
    _listas.add(nueva);
    notifyListeners();
    return nueva;
  }

  void borrarLista(String id) {
    final i = _listas.indexWhere((l) => l.id == id);
    if (i < 0) return;
    _borrada = (_listas.removeAt(i), i);
    notifyListeners();
  }

  /// Vuelve a poner la última lista borrada donde estaba.
  ListaCompra? deshacerBorrado() {
    final borrada = _borrada;
    if (borrada == null) return null;
    final (lista, i) = borrada;
    _listas.insert(i.clamp(0, _listas.length), lista);
    _borrada = null;
    notifyListeners();
    return lista;
  }

  /// Añade [producto] a la lista. Si ya estaba, suma las unidades (la
  /// interfaz evita este caso llevando a la ficha del producto existente).
  void anadirProducto(String idLista, Producto producto, int unidades) {
    _borrada = null;
    final existente = linea(idLista, producto.id);
    if (existente != null) {
      existente.unidades += unidades;
    } else {
      lista(idLista)?.lineas.add(LineaLista(producto, unidades));
    }
    notifyListeners();
  }

  void fijarUnidades(String idLista, String idProducto, int unidades) {
    _borrada = null;
    linea(idLista, idProducto)?.unidades = unidades;
    notifyListeners();
  }

  void marcar(String idLista, String idProducto, bool marcada) {
    _borrada = null;
    linea(idLista, idProducto)?.marcada = marcada;
    notifyListeners();
  }
}

/// Única instancia, compartida por todas las pantallas.
final almacen = Almacen();
