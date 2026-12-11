import 'package:flutter/material.dart';

import '../error/failures.dart';
import '../theme/app_colors.dart';
import 'haptics.dart';

/// Tipo de aviso: define color, ícono y vibración.
enum TipoAviso {
  /// Operación completada.
  exito(Icons.check_circle_rounded),

  /// Información neutra.
  info(Icons.info_rounded),

  /// Algo salió mal.
  error(Icons.error_rounded);

  const TipoAviso(this.icono);

  /// Color de acento en el modo vigente.
  Color color(AppColors c) => switch (this) {
    exito => c.sello,
    info => c.primario,
    error => c.peligro,
  };

  /// Ícono.
  final IconData icono;
}

/// SnackBars consistentes: flotantes, con acento de color, ícono, háptico
/// y anuncio a lectores de pantalla. Un solo punto para toda la app.
abstract final class Avisos {
  /// Muestra un aviso y reemplaza el anterior.
  static void mostrar(
    BuildContext context,
    String mensaje, {
    TipoAviso tipo = TipoAviso.info,
    String? accion,
    VoidCallback? onAccion,
  }) {
    switch (tipo) {
      case TipoAviso.exito:
        Haptics.exito();
      case TipoAviso.error:
        Haptics.advertencia();
      case TipoAviso.info:
        Haptics.seleccion();
    }
    final ancho = MediaQuery.sizeOf(context).width;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          // En escritorio no ocupa todo el ancho: esquina inferior, como un toast.
          width: ancho >= 600 ? 420 : null,
          elevation: 6,
          backgroundColor: context.colores.superficieAlta,
          duration: Duration(
            milliseconds: tipo == TipoAviso.error ? 5000 : 3200,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: tipo.color(context.colores), width: 1.5),
          ),
          content: Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Icon(tipo.icono, color: tipo.color(context.colores)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    mensaje,
                    style: TextStyle(
                      color: context.colores.tinta,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          action: accion == null
              ? null
              : SnackBarAction(
                  label: accion,
                  textColor: tipo.color(context.colores),
                  onPressed: onAccion ?? () {},
                ),
        ),
      );
  }

  /// Atajo para fallos de dominio.
  static void fallo(
    BuildContext context,
    Failure f, {
    String? accion,
    VoidCallback? onAccion,
  }) => mostrar(
    context,
    f.mensaje,
    tipo: TipoAviso.error,
    accion: accion,
    onAccion: onAccion,
  );
}
