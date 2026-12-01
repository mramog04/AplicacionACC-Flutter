import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

/// Ilustración de un producto en un recuadro de [lado] px.
///
/// Es decorativa: el nombre del producto ya está en el título o en la fila,
/// así que el lector de pantalla no la lee (no se repite el nombre). Ayuda a
/// reconocer el producto de un vistazo a quien lee con dificultad.
class ImagenProducto extends StatelessWidget {
  const ImagenProducto({super.key, required this.imagen, required this.lado});

  /// Ruta del SVG en los assets.
  final String imagen;
  final double lado;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: lado,
        height: lado,
        padding: EdgeInsets.all(lado * 0.08),
        decoration: BoxDecoration(
          color: AppColors.fondoBarras,
          border: Border.all(color: AppColors.bordeSuave),
          borderRadius: BorderRadius.circular(AppSizes.radio),
        ),
        child: SvgPicture.asset(imagen, excludeFromSemantics: true),
      ),
    );
  }
}
