import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../error/failures.dart';
import '../error/result.dart';

/// Desbloqueo rápido con huella / Face ID mediante `local_auth`.
///
/// La biometría NO reemplaza la sesión de Supabase: solo protege el acceso
/// local a una sesión ya existente (el JWT sigue cifrado en el Keystore).
/// Si el dispositivo no tiene biometría, se acepta el PIN/patrón del sistema.
class ServicioBiometrico {
  /// Crea el servicio. [auth] es inyectable para pruebas.
  ServicioBiometrico({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// `true` si el dispositivo puede autenticar localmente (nunca en web).
  Future<bool> disponible() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported();
    } on PlatformException {
      return false;
    }
  }

  /// Solicita autenticación al usuario.
  ///
  /// [transaccionSensible] (Android) muestra el diálogo sin confirmación
  /// implícita de Face Unlock: el usuario debe confirmar explícitamente.
  Future<Result<void>> autenticar({
    String motivo = 'Confirma que eres tú para abrir Talachas',
    bool transaccionSensible = false,
  }) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: motivo,
        options: AuthenticationOptions(
          stickyAuth: true,
          biometricOnly:
              false, // accesibilidad: se acepta PIN/patrón del sistema
          sensitiveTransaction: transaccionSensible,
        ),
      );
      return ok
          ? const Ok(null)
          : const Err(AuthFailure('No se pudo verificar tu identidad.'));
    } on PlatformException catch (e) {
      final bloqueado =
          e.code == 'LockedOut' || e.code == 'PermanentlyLockedOut';
      return Err(
        PermissionFailure(
          bloqueado
              ? 'Demasiados intentos. Usa el PIN del teléfono.'
              : 'Biometría no disponible.',
          permanente: e.code == 'PermanentlyLockedOut',
        ),
      );
    }
  }
}
