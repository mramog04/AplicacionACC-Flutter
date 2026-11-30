// Modelos y datos de ejemplo. El estado que cambia vive en almacen.dart.

/// Secciones del catálogo, para buscar sin escribir.
enum Categoria {
  lacteosHuevos('Lácteos y huevos'),
  panaderia('Panadería'),
  frutaVerdura('Fruta y verdura'),
  despensa('Despensa'),
  bebidas('Bebidas');

  const Categoria(this.nombre);
  final String nombre;
}

class Producto {
  const Producto({
    required this.id,
    required this.nombre,
    required this.marca,
    required this.formato,
    required this.precio,
    required this.descripcion,
    required this.categoria,
    required this.imagen,
  });

  final String id;
  final String nombre;
  final String marca;
  final String formato;
  final double precio;
  final String descripcion;
  final Categoria categoria;

  /// Ilustración (SVG en assets/productos/). Es decorativa: el nombre ya
  /// identifica el producto.
  final String imagen;
}

/// Producto dentro de una lista, con sus unidades y si ya se ha cogido
/// (marcado) en el modo compra.
class LineaLista {
  LineaLista(this.producto, this.unidades, {this.marcada = false});

  final Producto producto;
  int unidades;
  bool marcada;

  double get subtotal => producto.precio * unidades;
}

class ListaCompra {
  ListaCompra({required this.id, required this.nombre, required this.lineas});

  final String id;
  final String nombre;
  final List<LineaLista> lineas;

  double get total => lineas.fold(0, (suma, l) => suma + l.subtotal);
  int get marcadas => lineas.where((l) => l.marcada).length;
  bool get completa => lineas.isNotEmpty && marcadas == lineas.length;
}

const productosEjemplo = <Producto>[
  Producto(
    id: 'p1',
    nombre: 'Leche entera',
    marca: 'Granja del Valle',
    formato: 'Brik de 1 litro',
    precio: 0.95,
    descripcion: 'Leche entera de vaca, UHT.',
    categoria: Categoria.lacteosHuevos,
    imagen: 'assets/productos/leche.svg',
  ),
  Producto(
    id: 'p2',
    nombre: 'Pan de molde integral',
    marca: 'Horno Real',
    formato: 'Paquete de 460 g',
    precio: 1.65,
    descripcion: 'Pan de molde de harina integral, sin corteza.',
    categoria: Categoria.panaderia,
    imagen: 'assets/productos/pan.svg',
  ),
  Producto(
    id: 'p3',
    nombre: 'Huevos camperos',
    marca: 'Corral Norte',
    formato: 'Docena',
    precio: 2.80,
    descripcion: 'Huevos de gallinas criadas en libertad, talla L.',
    categoria: Categoria.lacteosHuevos,
    imagen: 'assets/productos/huevos.svg',
  ),
  Producto(
    id: 'p4',
    nombre: 'Tomates en rama',
    marca: 'Huerta Local',
    formato: 'Bandeja de 1 kg',
    precio: 2.25,
    descripcion: 'Tomates maduros en rama.',
    categoria: Categoria.frutaVerdura,
    imagen: 'assets/productos/tomates.svg',
  ),
  Producto(
    id: 'p5',
    nombre: 'Aceite de oliva virgen extra',
    marca: 'Olivar del Sur',
    formato: 'Botella de 1 litro',
    precio: 8.90,
    descripcion: 'Aceite de oliva virgen extra de primera prensada en frío.',
    categoria: Categoria.despensa,
    imagen: 'assets/productos/aceite.svg',
  ),
  Producto(
    id: 'p6',
    nombre: 'Pasta espagueti',
    marca: 'Molino Alto',
    formato: 'Paquete de 500 g',
    precio: 0.85,
    descripcion: 'Pasta de sémola de trigo duro.',
    categoria: Categoria.despensa,
    imagen: 'assets/productos/pasta.svg',
  ),
  Producto(
    id: 'p7',
    nombre: 'Queso curado',
    marca: 'Quesería Montaña',
    formato: 'Cuña de 250 g',
    precio: 4.10,
    descripcion: 'Queso de oveja curado durante 6 meses.',
    categoria: Categoria.lacteosHuevos,
    imagen: 'assets/productos/queso.svg',
  ),
  Producto(
    id: 'p8',
    nombre: 'Vino tinto',
    marca: 'Bodega Ribera',
    formato: 'Botella de 75 cl',
    precio: 6.50,
    descripcion: 'Vino tinto crianza.',
    categoria: Categoria.bebidas,
    imagen: 'assets/productos/vino.svg',
  ),
];

/// Listas con las que arranca la aplicación (nuevas en cada llamada).
List<ListaCompra> crearListasEjemplo() => [
  ListaCompra(
    id: '1',
    nombre: 'Compra semanal',
    lineas: [
      LineaLista(productosEjemplo[0], 6),
      LineaLista(productosEjemplo[1], 1),
      LineaLista(productosEjemplo[2], 1),
      LineaLista(productosEjemplo[3], 2),
    ],
  ),
  ListaCompra(
    id: '2',
    nombre: 'Cena del sábado',
    lineas: [
      LineaLista(productosEjemplo[5], 2),
      LineaLista(productosEjemplo[6], 1),
      LineaLista(productosEjemplo[7], 1),
    ],
  ),
];

Producto? buscarProducto(String id) {
  for (final p in productosEjemplo) {
    if (p.id == id) return p;
  }
  return null;
}

/// Formatea un precio al estilo español: «12,35 €».
String formatearPrecio(double precio) =>
    '${precio.toStringAsFixed(2).replaceAll('.', ',')} €';

/// «1 unidad» / «3 unidades».
String contarUnidades(int n) => n == 1 ? '1 unidad' : '$n unidades';

/// «1 producto» / «3 productos».
String contarProductos(int n) => n == 1 ? '1 producto' : '$n productos';
