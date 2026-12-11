import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/breakpoints.dart';

/// Contenedor de carga con barrido de luz ("shimmer") reactivo.
///
/// Respeta "reducir movimiento": si el sistema lo pide, se muestra estático.
/// Se anuncia a lectores de pantalla como "Cargando".
class Skeleton extends StatefulWidget {
  /// Crea un esqueleto de [width] × [height].
  const Skeleton({super.key, this.width, this.height = 16, this.radius = 6});

  /// Esqueleto circular (avatares).
  const Skeleton.circulo({super.key, double size = 48})
    : width = size,
      height = size,
      radius = 999;

  /// Ancho; `null` = ocupa el ancho disponible.
  final double? width;

  /// Alto en dp.
  final double height;

  /// Radio de las esquinas.
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.sinAnimaciones) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cargando',
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t =
              _ctrl.value * 3 -
              1; // -1 → 2: el brillo cruza de izquierda a derecha
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(t - 1, 0),
                end: Alignment(t, 0),
                colors: [
                  context.colores.superficieAlta,
                  context.colores.fondo,
                  context.colores.superficieAlta,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
