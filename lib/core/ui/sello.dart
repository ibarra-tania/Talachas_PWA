import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Sello de goma: la marca de identidad de Talachas.
///
/// En la libreta de un maestro, cada trabajo que el cliente confirma "recibe
/// su sello". Por eso el sello es el único elemento llamativo de la interfaz y
/// solo aparece cuando hay una verificación real.
///
/// Para que no parezca un ícono repetido, cada sello es distinto: el
/// [semilla] (normalmente el id del trabajo) decide su giro y su desgaste de
/// tinta, como pasa con un sello físico.
class Sello extends StatelessWidget {
  /// Sello de trabajo verificado.
  const Sello({
    super.key,
    this.tamano = 88,
    this.semilla = '',
    this.centro,
    this.arriba = 'TRABAJO VERIFICADO',
    this.abajo = 'TALACHAS',
    this.color,
    this.etiquetaAccesible = 'Sello de trabajo verificado',
  }) : _vacio = false;

  /// Sello "en blanco" para estados vacíos (trazo tenue, sin texto central).
  const Sello.vacio({super.key, this.tamano = 132, this.semilla = 'vacio'})
    : centro = null,
      arriba = 'AQUÍ VA TU PRIMER SELLO',
      abajo = 'TALACHAS',
      color = null,
      _vacio = true,
      etiquetaAccesible = 'Todavía no tienes trabajos verificados';

  /// Diámetro en dp.
  final double tamano;

  /// Texto que hace único al sello (id del trabajo, slug…).
  final String semilla;

  /// Texto grande al centro (número de trabajos, fecha). `null` = palomita.
  final String? centro;

  /// Leyenda del arco superior (los sellos de goma van en mayúsculas).
  final String arriba;

  /// Leyenda del arco inferior.
  final String abajo;

  /// Color de la tinta (por omisión, el verde de verificado).
  final Color? color;

  final bool _vacio;

  /// Descripción para lectores de pantalla.
  final String etiquetaAccesible;

  @override
  Widget build(BuildContext context) => Semantics(
    label: etiquetaAccesible + (centro == null ? '' : ': $centro'),
    image: true,
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(tamano),
          painter: _SelloPainter(
            semilla: semilla.hashCode,
            centro: centro,
            arriba: arriba,
            abajo: abajo,
            color:
                color ??
                (_vacio ? context.colores.borde : context.colores.sello),
            estilo: AppTheme.rotulo(
              const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SelloPainter extends CustomPainter {
  _SelloPainter({
    required this.semilla,
    required this.centro,
    required this.arriba,
    required this.abajo,
    required this.color,
    required this.estilo,
  });

  final int semilla;
  final String? centro;
  final String arriba;
  final String abajo;
  final Color color;
  final TextStyle estilo;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final azar = Random(semilla);
    // Giro de -11° a -3°: nadie sella perfectamente derecho.
    final giro = -(3 + azar.nextDouble() * 8) * pi / 180;

    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(giro)
      // Capa propia para poder "comernos" tinta y simular el desgaste.
      ..saveLayer(Rect.fromCircle(center: Offset.zero, radius: r), Paint());

    final tinta = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    canvas
      ..drawCircle(Offset.zero, r * 0.94, tinta..strokeWidth = r * 0.075)
      ..drawCircle(Offset.zero, r * 0.68, tinta..strokeWidth = r * 0.03);

    final tamLeyenda = r * 0.17;
    _arco(canvas, arriba, radio: r * 0.81, tamano: tamLeyenda, superior: true);
    _arco(canvas, abajo, radio: r * 0.81, tamano: tamLeyenda, superior: false);

    // Separadores a los lados, entre las dos leyendas.
    final punto = Paint()..color = color;
    canvas
      ..drawCircle(Offset(-r * 0.81, 0), r * 0.035, punto)
      ..drawCircle(Offset(r * 0.81, 0), r * 0.035, punto);

    if (centro == null) {
      final palomita = Path()
        ..moveTo(-r * 0.28, r * 0.02)
        ..lineTo(-r * 0.07, r * 0.24)
        ..lineTo(r * 0.32, -r * 0.22);
      canvas.drawPath(
        palomita,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter,
      );
    } else {
      final tp = TextPainter(
        text: TextSpan(
          text: centro,
          style: estilo.copyWith(color: color, fontSize: r * 0.5, height: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: r * 1.2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    }

    // Desgaste: motas sin tinta, distintas en cada sello.
    final borra = Paint()..blendMode = BlendMode.dstOut;
    for (var i = 0; i < 70; i++) {
      final a = azar.nextDouble() * 2 * pi;
      final d = sqrt(azar.nextDouble()) * r;
      canvas.drawCircle(
        Offset(cos(a) * d, sin(a) * d),
        r * (0.008 + azar.nextDouble() * 0.028),
        borra,
      );
    }

    canvas
      ..restore()
      ..restore();
  }

  /// Escribe [texto] siguiendo el círculo de radio [radio].
  void _arco(
    Canvas canvas,
    String texto, {
    required double radio,
    required double tamano,
    required bool superior,
  }) {
    final letras = [
      for (final c in texto.split(''))
        TextPainter(
          text: TextSpan(
            text: c,
            style: estilo.copyWith(
              color: color,
              fontSize: tamano,
              height: 1,
              letterSpacing: 0,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final espacio = tamano * 0.12;
    final total =
        letras.fold<double>(0, (s, l) => s + l.width + espacio) - espacio;
    // Nunca más de ~150° de arco: si no cabe, se comprime el espaciado.
    final barrido = min(total / radio, 150 * pi / 180);
    final escala = barrido / (total / radio);

    var recorrido = 0.0;
    for (final l in letras) {
      final centroLetra = (recorrido + l.width / 2) * escala / radio;
      final angulo = superior
          ? -barrido / 2 + centroLetra
          : barrido / 2 - centroLetra;
      canvas
        ..save()
        ..rotate(angulo)
        ..translate(0, superior ? -radio : radio);
      l.paint(canvas, Offset(-l.width / 2, -l.height / 2));
      canvas.restore();
      recorrido += l.width + espacio;
    }
  }

  @override
  bool shouldRepaint(_SelloPainter old) =>
      old.semilla != semilla ||
      old.centro != centro ||
      old.color != color ||
      old.arriba != arriba;
}
