import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/trabajo.dart';

/// Etapa del recorrido de un trabajo hasta volverse evidencia pública.
enum EtapaRecorrido {
  /// Fotos tomadas y selladas en el teléfono.
  capturado,

  /// Trabajo y fotos guardados en Supabase.
  subido,

  /// El cliente escaneó el QR (o usó el código de 6 dígitos).
  confirmado,

  /// Visible en el perfil público (`/m/<slug>`).
  publico,
}

/// Traducción única del estado técnico (`EstadoSync` × `EstadoTrabajo`) a lo
/// que ve el maestro: etiqueta, color, ícono, qué sigue y en qué paso va.
///
/// Centralizarlo evita que la lista, el detalle y el tablero digan cosas
/// distintas sobre el mismo trabajo.
class EstadoVisual {
  const EstadoVisual._({
    required this.etiqueta,
    required this.color,
    required this.icono,
    required this.siguiente,
    required this.completadas,
    this.error = false,
  });

  /// Calcula el estado visual de [t].
  factory EstadoVisual.de(Trabajo t) => switch ((t.estadoSync, t.estado)) {
        (EstadoSync.fallido, _) => const EstadoVisual._(
            etiqueta: 'Error al enviar',
            color: AppColors.peligro,
            icono: Icons.error_rounded,
            siguiente: 'No se pudo subir después de varios intentos. Toca "Enviar ahora" para reintentar.',
            completadas: 1,
            error: true,
          ),
        (EstadoSync.pendiente, _) => const EstadoVisual._(
            etiqueta: 'En el teléfono',
            color: AppColors.ladrillo,
            icono: Icons.phone_android_rounded,
            siguiente: 'Está guardado en tu celular. Se sube solo en cuanto haya señal.',
            completadas: 1,
          ),
        (EstadoSync.enviando, _) => const EstadoVisual._(
            etiqueta: 'Subiendo…',
            color: AppColors.primario,
            icono: Icons.cloud_upload_rounded,
            siguiente: 'Se está subiendo a la nube.',
            completadas: 1,
          ),
        (EstadoSync.sincronizado, EstadoTrabajo.pendienteConfirmacion) => const EstadoVisual._(
            etiqueta: 'Falta confirmación',
            color: AppColors.alerta,
            icono: Icons.qr_code_2_rounded,
            siguiente: 'Ya está en la nube. Muéstrale el QR a tu cliente para que confirme el trabajo; '
                'hasta entonces no aparece en tu perfil público.',
            completadas: 2,
          ),
        (EstadoSync.sincronizado, EstadoTrabajo.enRevision) => const EstadoVisual._(
            etiqueta: 'En revisión',
            color: AppColors.primario,
            icono: Icons.policy_rounded,
            siguiente: 'El sistema antifraude detectó algo inusual (p. ej. una foto repetida). '
                'Se revisa antes de publicarlo.',
            completadas: 2,
          ),
        (EstadoSync.sincronizado, EstadoTrabajo.verificado) => const EstadoVisual._(
            etiqueta: 'Verificado',
            color: AppColors.sello,
            icono: Icons.verified_rounded,
            siguiente: 'Tu cliente lo confirmó. Ya cuenta en tu reputación y se ve en tu perfil público.',
            completadas: 4,
          ),
      };

  /// Texto corto.
  final String etiqueta;

  /// Color del estado.
  final Color color;

  /// Ícono del estado.
  final IconData icono;

  /// Explicación de qué pasa ahora y qué sigue.
  final String siguiente;

  /// Etapas del recorrido ya cumplidas (0–4).
  final int completadas;

  /// El paso actual falló.
  final bool error;

  /// Etapa en la que está (la primera no cumplida), o `null` si terminó.
  EtapaRecorrido? get actual => completadas >= EtapaRecorrido.values.length ? null : EtapaRecorrido.values[completadas];
}
