import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';

/// Colección que cambia de forma según el dispositivo, en vez de estirar
/// la versión móvil:
/// * **Compacta (< 600 dp):** lista vertical de una columna (lectura con el pulgar).
/// * **Media / expandida:** rejilla cuyo número de columnas depende del ancho
///   real ([anchoMaximoCelda]) y no de una cifra fija.
///
/// Es un *sliver*: se usa dentro de un `CustomScrollView` para que cabecera,
/// filtros y resultados compartan un solo desplazamiento.
class SliverAdaptativo extends StatelessWidget {
  /// Crea la colección.
  const SliverAdaptativo({
    super.key,
    required this.cantidad,
    required this.constructor,
    this.anchoMaximoCelda = 360,
    this.proporcionCelda = 1.15,
    this.altoCelda,
    this.separacion = 12,
  });

  /// Número de elementos.
  final int cantidad;

  /// Construye el elemento [indice]; recibe si se pinta en rejilla.
  final Widget Function(BuildContext context, int indice, bool enRejilla) constructor;

  /// Ancho máximo de cada celda de la rejilla.
  final double anchoMaximoCelda;

  /// Ancho / alto de cada celda en la rejilla (se ignora si [altoCelda] no es nulo).
  final double proporcionCelda;

  /// Alto fijo de cada celda en la rejilla (evita desbordamientos en tabletas/escritorio).
  final double? altoCelda;

  /// Espacio entre elementos.
  final double separacion;

  @override
  Widget build(BuildContext context) {
    if (context.claseTamano == ClaseTamano.compacta) {
      return SliverList.separated(
        itemCount: cantidad,
        separatorBuilder: (_, _) => SizedBox(height: separacion),
        itemBuilder: (c, i) => constructor(c, i, false),
      );
    }
    return SliverGrid.builder(
      itemCount: cantidad,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: anchoMaximoCelda,
        mainAxisSpacing: separacion,
        crossAxisSpacing: separacion,
        childAspectRatio: proporcionCelda,
        mainAxisExtent: altoCelda,
      ),
      itemBuilder: (c, i) => constructor(c, i, true),
    );
  }
}
