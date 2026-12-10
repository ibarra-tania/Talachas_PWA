import 'package:equatable/equatable.dart';

/// Error de dominio tipado.
///
/// Las capas `data` traducen excepciones de infraestructura (Postgrest,
/// Storage, SQLite, plataforma) a un [Failure]; `domain` y `presentation`
/// nunca ven excepciones de terceros.
sealed class Failure extends Equatable {
  /// Crea un fallo con un [mensaje] apto para mostrarse al usuario.
  const Failure(this.mensaje, {this.codigo});

  /// Mensaje en español, sin datos personales.
  final String mensaje;

  /// Código técnico opcional (p. ej. SQLSTATE `42501`).
  final String? codigo;

  @override
  List<Object?> get props => [runtimeType, mensaje, codigo];
}

/// Sin conexión o tiempo de espera agotado. Es reintentable.
final class NetworkFailure extends Failure {
  /// Crea un fallo de red.
  const NetworkFailure([
    super.mensaje =
        'Sin conexión. Lo guardamos y lo enviamos al volver la señal.',
  ]);
}

/// El servidor rechazó la operación (RLS, validación, conflicto).
final class ServerFailure extends Failure {
  /// Crea un fallo de servidor.
  const ServerFailure(super.mensaje, {super.codigo});
}

/// Sesión ausente o expirada.
final class AuthFailure extends Failure {
  /// Crea un fallo de autenticación.
  const AuthFailure([super.mensaje = 'Tu sesión expiró. Vuelve a entrar.']);
}

/// Permiso de hardware denegado (cámara, ubicación, biometría).
final class PermissionFailure extends Failure {
  /// Crea un fallo de permisos.
  const PermissionFailure(super.mensaje, {this.permanente = false});

  /// `true` si el usuario debe habilitarlo desde Ajustes del sistema.
  final bool permanente;

  @override
  List<Object?> get props => [...super.props, permanente];
}

/// Datos de entrada que violan una regla de negocio.
final class ValidationFailure extends Failure {
  /// Crea un fallo de validación.
  const ValidationFailure(super.mensaje, {super.codigo});
}

/// Error del almacenamiento local (SQLite / IndexedDB).
final class CacheFailure extends Failure {
  /// Crea un fallo de almacenamiento local.
  const CacheFailure([super.mensaje = 'No pudimos guardar en el teléfono.']);
}
