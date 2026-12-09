import 'package:flutter/material.dart';

import '../../../../core/platform/imagen_local.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/ui/skeleton.dart';
import '../../domain/entities/fuente_foto.dart';

/// Pinta una foto de evidencia venga del teléfono o de la nube.
///
/// [fuente] `null` = todavía resolviendo (muestra un skeleton).
class FotoTrabajo extends StatelessWidget {
  /// Crea la vista.
  const FotoTrabajo({super.key, required this.fuente, this.fit = BoxFit.cover, this.anchoCache});

  /// Origen de la foto.
  final FuenteFoto? fuente;

  /// Ajuste de la imagen.
  final BoxFit fit;

  /// Ancho de decodificación (ahorra memoria en miniaturas).
  final int? anchoCache;

  @override
  Widget build(BuildContext context) => switch (fuente) {
        null => const Skeleton(height: double.infinity, radius: 0),
        FotoLocal(:final ruta) => imagenLocal(ruta, fit: fit, anchoCache: anchoCache, error: (_, _, _) => const _SinFoto()),
        FotoRemota(:final url) => Image.network(
            url,
            fit: fit,
            cacheWidth: anchoCache,
            gaplessPlayback: true,
            loadingBuilder: (_, child, progreso) =>
                progreso == null ? child : const Skeleton(height: double.infinity, radius: 0),
            errorBuilder: (_, _, _) => const _SinFoto(),
          ),
        FotoNoDisponible() => const _SinFoto(),
      };
}

class _SinFoto extends StatelessWidget {
  const _SinFoto();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: context.colores.superficieAlta,
        child: Center(
          child: Tooltip(
            message: 'Foto en la nube: se ve cuando haya señal',
            child: Icon(Icons.cloud_off_rounded, color: context.colores.tintaSuave),
          ),
        ),
      );
}
