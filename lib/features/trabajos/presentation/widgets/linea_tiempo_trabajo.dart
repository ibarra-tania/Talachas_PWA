import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'estado_visual.dart';

/// Línea de tiempo vertical: captura → nube → confirmación → perfil público.
///
/// Responde la pregunta "¿por qué no aparece mi trabajo?" mostrando en qué
/// paso va y qué falta.
class LineaTiempoTrabajo extends StatelessWidget {
  /// Crea la línea de tiempo.
  const LineaTiempoTrabajo(this.estado, {super.key});

  /// Estado visual del trabajo.
  final EstadoVisual estado;

  static const _pasos = {
    EtapaRecorrido.capturado: (
      'Evidencia capturada',
      'Fotos selladas con hora y ubicación en tu celular.',
    ),
    EtapaRecorrido.subido: (
      'Subida a la nube',
      'El trabajo y las fotos se guardan en el servidor.',
    ),
    EtapaRecorrido.confirmado: (
      'Confirmada por tu cliente',
      'Tu cliente escanea el QR o escribe el código.',
    ),
    EtapaRecorrido.publico: (
      'Visible en tu perfil público',
      'Cualquiera con tu enlace la puede ver.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final etapas = EtapaRecorrido.values;
    return Column(
      children: [
        for (var i = 0; i < etapas.length; i++)
          _Paso(
            titulo: _pasos[etapas[i]]!.$1,
            detalle: _pasos[etapas[i]]!.$2,
            hecho: i < estado.completadas,
            actual: etapas[i] == estado.actual,
            error: estado.error && etapas[i] == estado.actual,
            color: estado.color,
            ultimo: i == etapas.length - 1,
          ),
      ],
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.titulo,
    required this.detalle,
    required this.hecho,
    required this.actual,
    required this.error,
    required this.color,
    required this.ultimo,
  });

  final String titulo;
  final String detalle;
  final bool hecho;
  final bool actual;
  final bool error;
  final Color color;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final (Color c, IconData icono) = hecho
        ? (context.colores.sello, Icons.check_rounded)
        : error
        ? (context.colores.peligro, Icons.priority_high_rounded)
        : actual
        ? (color, Icons.more_horiz_rounded)
        : (context.colores.borde, Icons.circle_outlined);
    return Semantics(
      label:
          '$titulo: ${hecho
              ? 'listo'
              : actual
              ? 'en curso'
              : 'pendiente'}',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 32,
              child: Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: hecho || actual
                          ? c.withValues(alpha: hecho ? 1 : 0.18)
                          : context.colores.fondo,
                      shape: BoxShape.circle,
                      border: Border.all(color: c, width: 2),
                    ),
                    child: Icon(
                      icono,
                      size: 16,
                      color: hecho ? context.colores.sobrePrimario : c,
                    ),
                  ),
                  if (!ultimo)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        color: hecho
                            ? context.colores.sello
                            : context.colores.borde,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 3, bottom: ultimo ? 0 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: hecho || actual
                            ? context.colores.tinta
                            : context.colores.tintaSuave,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: TextStyle(
                        color: context.colores.tintaSuave,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
