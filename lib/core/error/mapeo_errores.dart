import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'failures.dart';

/// Traduce cualquier excepción de infraestructura a un [Failure] de dominio.
///
/// Centralizar el mapeo garantiza mensajes consistentes y evita filtrar
/// detalles técnicos (o datos personales) a la interfaz.
Failure mapearError(Object error) {
  return switch (error) {
    TimeoutException() => const NetworkFailure(),
    AuthException() => const AuthFailure(),
    // 42501 también lo usan RAISE de negocio (TRABAJO_NO_CONFIRMABLE,
    // ROL_NO_PERMITIDO): su mensaje propio va primero.
    PostgrestException(:final code, :final message) when code == '42501' =>
      ServerFailure(_mensajeNegocio(message) ?? 'No tienes permiso para esta acción.', codigo: code),
    PostgrestException(:final code) when code == 'PGRST301' || code == '401' => const AuthFailure(),
    PostgrestException(:final code, :final message) =>
      ServerFailure(_mensajeNegocio(message) ?? 'El servidor rechazó la operación.', codigo: code),
    StorageException(:final statusCode) when statusCode == '413' =>
      const ValidationFailure('La foto supera 500 KB.'),
    StorageException(:final statusCode) => ServerFailure('No se pudo subir la foto.', codigo: statusCode),
    FunctionException(:final status) when status == 401 => const AuthFailure(),
    FunctionException(:final status) => ServerFailure('Servicio no disponible.', codigo: '$status'),
    _ when _esErrorDeRed(error) => const NetworkFailure(),
    _ => const ServerFailure('Ocurrió un error inesperado.'),
  };
}

/// Mensajes de negocio lanzados por las funciones SQL (RAISE EXCEPTION).
String? _mensajeNegocio(String message) => switch (message) {
      'AVAL_NO_PERMITIDO' => 'Necesitas 5 trabajos verificados y máximo 3 avales al mes.',
      'HORA_CAPTURA_INVALIDA' => 'La hora del teléfono no es válida. Revisa la fecha del sistema.',
      'TRABAJO_NO_CONFIRMABLE' => 'Este trabajo todavía no está en el servidor o ya no espera confirmación.',
      'YA_CONFIRMADO' => 'Este trabajo ya fue confirmado.',
      'LIMITE_DIRECCIONES' => 'Puedes guardar hasta 10 direcciones. Borra una para agregar otra.',
      'DIRECCION_NO_ENCONTRADA' => 'Esa dirección ya no existe. Recarga la lista.',
      'ROL_NO_PERMITIDO' => 'Tu tipo de cuenta no se puede cambiar desde aquí.',
      _ => null,
    };

/// Heurística independiente de plataforma (no se puede importar dart:io en web).
bool _esErrorDeRed(Object error) {
  final texto = error.toString();
  return texto.contains('SocketException') ||
      texto.contains('ClientException') ||
      texto.contains('Failed host lookup') ||
      texto.contains('Connection closed') ||
      texto.contains('XMLHttpRequest error');
}
