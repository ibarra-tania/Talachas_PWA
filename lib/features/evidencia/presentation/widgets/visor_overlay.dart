import 'package:flutter/material.dart';

import '../../../../core/config/env.dart';
import '../../../../core/theme/app_colors.dart';

/// Retícula del visor con esquinas de encuadre e indicador de precisión GPS.
///
/// El color del indicador anticipa si la foto será aceptada:
/// verde ≤ 20 m, ámbar ≤ umbral, óxido > umbral (se rechazará).
class VisorOverlay extends StatelessWidget {
  /// Crea el overlay.
  const VisorOverlay({
    super.key,
    required this.precisionGps,
    required this.procesando,
  });

  /// Precisión actual en metros.
  final double? precisionGps;

  /// Atenúa el visor mientras se procesa la foto.
  final bool procesando;

  @override
  Widget build(BuildContext context) {
    final (color, texto) = switch (precisionGps) {
      double p when p <= 20 => (context.colores.sello, 'GPS ±${p.round()} m'),
      double p when p <= Env.gpsPrecisionMaximaM => (
        context.colores.primario,
        'GPS ±${p.round()} m',
      ),
      double p => (context.colores.ladrillo, 'GPS débil ±${p.round()} m'),
      null => (context.colores.tintaSuave, 'Buscando GPS…'),
    };

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 96, 32, 260),
              child: CustomPaint(painter: _EsquinasPainter()),
            ),
          ),
          Positioned(
            top: 72,
            left: 0,
            right: 0,
            child: Center(
              child: Semantics(
                liveRegion: true,
                label: texto,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.gps_fixed_rounded,
                        size: 14,
                        color: context.colores.sobrePrimario,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        texto,
                        style: TextStyle(
                          color: context.colores.sobrePrimario,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: procesando ? 0.45 : 0,
            duration: const Duration(milliseconds: 150),
            child: const ColoredBox(
              color: Colors.black,
              child: SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _EsquinasPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = AppColors.visorTexto
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;
    const l = 28.0;
    final esquinas = [
      (Offset.zero, const Offset(l, 0), const Offset(0, l)),
      (Offset(s.width, 0), Offset(s.width - l, 0), Offset(s.width, l)),
      (Offset(0, s.height), Offset(l, s.height), Offset(0, s.height - l)),
      (
        Offset(s.width, s.height),
        Offset(s.width - l, s.height),
        Offset(s.width, s.height - l),
      ),
    ];
    for (final (c, a, b) in esquinas) {
      canvas
        ..drawLine(c, a, paint)
        ..drawLine(c, b, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
