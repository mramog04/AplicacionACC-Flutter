// Modelos y datos de ejemplo. El estado que cambia vive en almacen.dart.

import '../preferencias.dart';

/// Secciones del catálogo, para buscar sin escribir.
enum Categoria {
  lacteosHuevos('Lácteos y huevos', 'Dairy and eggs'),
  panaderia('Panadería', 'Bakery'),
  frutaVerdura('Fruta y verdura', 'Fruit and vegetables'),
  despensa('Despensa', 'Pantry'),
  bebidas('Bebidas', 'Drinks');

  const Categoria(this._es, this._en);
  final String _es;
  final String _en;

  String get nombre => tr(_es, _en);
}

/// Producto del catálogo. Nombre, formato y descripción están en los dos
/// idiomas (la marca es un nombre propio y no se traduce); los getters
/// devuelven el del idioma elegido.
class Producto {
  const Producto({
    required this.id,
    required this.nombreEs,
    required this.nombreEn,
    required this.marca,
    required this.formatoEs,
    required this.formatoEn,
    required this.precio,
    required this.descripcionEs,
    required this.descripcionEn,
    required this.categoria,
    required this.imagen,
  });

  final String id;
  final String nombreEs;
  final String nombreEn;
  final String marca;
  final String formatoEs;
  final String formatoEn;
  final double precio;
  final String descripcionEs;
  final String descripcionEn;
  final Categoria categoria;

  String get nombre => tr(nombreEs, nombreEn);
  String get formato => tr(formatoEs, formatoEn);
  String get descripcion => tr(descripcionEs, descripcionEn);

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
    nombreEs: 'Leche entera',
    nombreEn: 'Whole milk',
    marca: 'Granja del Valle',
    formatoEs: 'Brik de 1 litro',
    formatoEn: '1 litre carton',
    precio: 0.95,
    descripcionEs: 'Leche entera de vaca, UHT.',
    descripcionEn: 'Whole cow’s milk, UHT.',
    categoria: Categoria.lacteosHuevos,
    imagen: 'assets/productos/leche.svg',
  ),
  Producto(
    id: 'p2',
    nombreEs: 'Pan de molde integral',
    nombreEn: 'Wholemeal sliced bread',
    marca: 'Horno Real',
    formatoEs: 'Paquete de 460 g',
    formatoEn: '460 g pack',
    precio: 1.65,
    descripcionEs: 'Pan de molde de harina integral, sin corteza.',
    descripcionEn: 'Wholemeal sliced bread, crustless.',
    categoria: Categoria.panaderia,
    imagen: 'assets/productos/pan.svg',
  ),
  Producto(
    id: 'p3',
    nombreEs: 'Huevos camperos',
    nombreEn: 'Free-range eggs',
    marca: 'Corral Norte',
    formatoEs: 'Docena',
    formatoEn: 'Dozen',
    precio: 2.80,
    descripcionEs: 'Huevos de gallinas criadas en libertad, talla L.',
    descripcionEn: 'Eggs from free-range hens, size L.',
    categoria: Categoria.lacteosHuevos,
    imagen: 'assets/productos/huevos.svg',
  ),
  Producto(
    id: 'p4',
    nombreEs: 'Tomates en rama',
    nombreEn: 'Vine tomatoes',
    marca: 'Huerta Local',
    formatoEs: 'Bandeja de 1 kg',
    formatoEn: '1 kg tray',
    precio: 2.25,
    descripcionEs: 'Tomates maduros en rama.',
    descripcionEn: 'Ripe vine tomatoes.',
    categoria: Categoria.frutaVerdura,
    imagen: 'assets/productos/tomates.svg',
  ),
  Producto(
    id: 'p5',
    nombreEs: 'Aceite de oliva virgen extra',
    nombreEn: 'Extra virgin olive oil',
    marca: 'Olivar del Sur',
    formatoEs: 'Botella de 1 litro',
    formatoEn: '1 litre bottle',
    precio: 8.90,
    descripcionEs: 'Aceite de oliva virgen extra de primera prensada en frío.',
    descripcionEn: 'Cold-pressed extra virgin olive oil.',
    categoria: Categoria.despensa,
    imagen: 'assets/productos/aceite.svg',
  ),
  Producto(
    id: 'p6',
    nombreEs: 'Pasta espagueti',
    nombreEn: 'Spaghetti pasta',
    marca: 'Molino Alto',
    formatoEs: 'Paquete de 500 g',
    formatoEn: '500 g pack',
    precio: 0.85,
    descripcionEs: 'Pasta de sémola de trigo duro.',
    descripcionEn: 'Durum wheat semolina pasta.',
    categoria: Categoria.despensa,
    imagen: 'assets/productos/pasta.svg',
  ),
  Producto(
    id: 'p7',
    nombreEs: 'Queso curado',
    nombreEn: 'Cured cheese',
    marca: 'Quesería Montaña',
    formatoEs: 'Cuña de 250 g',
    formatoEn: '250 g wedge',
    precio: 4.10,
    descripcionEs: 'Queso de oveja curado durante 6 meses.',
    descripcionEn: 'Sheep’s cheese cured for 6 months.',
    categoria: Categoria.lacteosHuevos,
    imagen: 'assets/productos/queso.svg',
  ),
  Producto(
    id: 'p8',
    nombreEs: 'Vino tinto',
    nombreEn: 'Red wine',
    marca: 'Bodega Ribera',
    formatoEs: 'Botella de 75 cl',
    formatoEn: '75 cl bottle',
    precio: 6.50,
    descripcionEs: 'Vino tinto crianza.',
    descripcionEn: 'Aged red wine.',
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

/// Formatea un precio según el idioma: «12,35 €» en español y «€12.35» en
/// inglés.
String formatearPrecio(double precio) {
  final cifra = precio.toStringAsFixed(2);
  return tr('${cifra.replaceAll('.', ',')} €', '€$cifra');
}

/// «1 unidad» / «3 unidades».
String contarUnidades(int n) =>
    n == 1 ? tr('1 unidad', '1 unit') : tr('$n unidades', '$n units');

/// «1 producto» / «3 productos».
String contarProductos(int n) =>
    n == 1 ? tr('1 producto', '1 product') : tr('$n productos', '$n products');
