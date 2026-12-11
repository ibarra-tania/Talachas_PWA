import 'package:flutter/material.dart';

import '../di/injector.dart';
import '../error/result.dart';
import '../ui/avisos.dart';
import 'servicio_biometrico.dart';

/// Verificación de identidad antes de acciones críticas, aunque la app ya
/// esté desbloqueada:
/// * Generar un QR de confirmación (alguien más podría autoconfirmarse).
/// * Cambiar o revocar permisos de privacidad.
/// * Eliminar la cuenta.
///
/// Si el dispositivo no tiene biometría ni PIN, se pide una confirmación
/// explícita en un diálogo (no se bloquea al usuario).
abstract final class AccionCritica {
  /// Devuelve `true` si el usuario verificó su identidad.
  static Future<bool> confirmar(
    BuildContext context, {
    required String motivo,
  }) async {
    final servicio = sl<ServicioBiometrico>();
    if (!await servicio.disponible()) {
      if (!context.mounted) return false;
      return await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Confirma la acción'),
              content: Text(motivo),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Confirmar'),
                ),
              ],
            ),
          ) ??
          false;
    }
    final r = await servicio.autenticar(
      motivo: motivo,
      transaccionSensible: true,
    );
    if (r case Err(:final failure) when context.mounted)
      Avisos.fallo(context, failure);
    return r.isOk;
  }
}
