import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../network/estado_red.dart';
import '../theme/app_colors.dart';
import '../theme/breakpoints.dart';

/// Barra de estado de red en tiempo real: Sin conexión / Sincronizando / En línea.
///
/// Es un widget "tonto": recibe el estado y lo pinta, para que móvil
/// (SyncBloc) y web (ConnectivityService) lo reutilicen igual.
/// Usa una región "live" para que los lectores de pantalla anuncien cambios.
class BannerConectividad extends StatelessWidget {
  /// Crea el banner.
  const BannerConectividad({
    super.key,
    required this.red,
    this.sincronizando = false,
    this.pendientes = 0,
  });

  /// Estado de la red.
  final EstadoRed red;

  /// `true` mientras la cola se está enviando.
  final bool sincronizando;

  /// Elementos en la cola offline.
  final int pendientes;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icono, String texto, bool visible) = switch ((
      red,
      sincronizando,
      pendientes,
    )) {
      (EstadoRed.sinConexion, _, final p) => (
        context.colores.ladrillo,
        Icons.cloud_off_rounded,
        p > 0
            ? 'Sin conexión. $p ${p == 1 ? 'trabajo guardado' : 'trabajos guardados'} en el teléfono'
            : (kIsWeb
                  ? 'Sin conexión. Te mostramos lo último que viste.'
                  : 'Sin conexión. Todo se guarda en el teléfono'),
        true,
      ),
      (EstadoRed.enLinea, true, final p) => (
        context.colores.primario,
        Icons.sync_rounded,
        'Sincronizando $p…',
        true,
      ),
      (EstadoRed.enLinea, false, final p) when p > 0 => (
        context.colores.primario,
        Icons.schedule_rounded,
        '$p pendientes de enviar',
        true,
      ),
      _ => (context.colores.sello, Icons.cloud_done_rounded, 'En línea', false),
    };
    final duracion = context.sinAnimaciones
        ? Duration.zero
        : const Duration(milliseconds: 280);

    return Semantics(
      liveRegion: true,
      child: AnimatedSize(
        duration: duracion,
        curve: Curves.easeOutCubic,
        child: !visible
            ? const SizedBox(width: double.infinity)
            : AnimatedContainer(
                duration: duracion,
                width: double.infinity,
                color: color,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    if (sincronizando)
                      SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: context.colores.sobrePrimario,
                        ),
                      )
                    else
                      Icon(
                        icono,
                        size: 18,
                        color: context.colores.sobrePrimario,
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        texto,
                        style: TextStyle(
                          color: context.colores.sobrePrimario,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
