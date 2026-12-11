import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/error/failures.dart';
import '../../core/error/mapeo_errores.dart';
import '../../core/error/result.dart';

/// Pedido de cotización de un visitante sin cuenta.
class SolicitudCotizacion extends Equatable {
  /// Crea la solicitud.
  const SolicitudCotizacion({
    required this.slug,
    required this.nombre,
    required this.contacto,
    required this.descripcion,
    required this.aceptaAviso,
    this.colonia,
    this.trampa = '',
  });

  /// Maestro destinatario.
  final String slug;

  /// Nombre del cliente.
  final String nombre;

  /// Teléfono o correo que el cliente comparte con el maestro.
  final String contacto;

  /// Qué necesita.
  final String descripcion;

  /// Colonia (opcional).
  final String? colonia;

  /// Aceptó el aviso de privacidad para este envío.
  final bool aceptaAviso;

  /// Campo trampa anti-bots (los humanos no lo ven).
  final String trampa;

  static final _telefono = RegExp(r'^\+?[\d\s()-]{10,20}$');
  static final _correo = RegExp(r'^[^\s@]{1,64}@[^\s@]{1,255}\.[a-zA-Z]{2,}$');

  /// Reglas idénticas a la Edge Function (validar antes de gastar red).
  ValidationFailure? validar() {
    final n = nombre.trim(), c = contacto.trim(), d = descripcion.trim();
    if (n.length < 2 || n.length > 80)
      return const ValidationFailure('Escribe tu nombre.', codigo: 'NOMBRE');
    if (!_telefono.hasMatch(c) && !_correo.hasMatch(c)) {
      return const ValidationFailure(
        'Escribe un teléfono de 10 dígitos o un correo.',
        codigo: 'CONTACTO',
      );
    }
    if (d.length < 10)
      return const ValidationFailure(
        'Cuéntale al maestro un poco más (mínimo 10 letras).',
        codigo: 'DESCRIPCION',
      );
    if (d.length > 1000)
      return const ValidationFailure(
        'Máximo 1000 caracteres.',
        codigo: 'DESCRIPCION',
      );
    if (!aceptaAviso)
      return const ValidationFailure(
        'Acepta el aviso de privacidad para enviar.',
        codigo: 'AVISO',
      );
    return null;
  }

  /// Cuerpo para la Edge Function.
  Map<String, Object?> toJson() => {
    'slug': slug,
    'nombre': nombre.trim(),
    'contacto': contacto.trim(),
    'descripcion': descripcion.trim(),
    'colonia': (colonia?.trim().isEmpty ?? true) ? null : colonia!.trim(),
    'acepta_aviso': aceptaAviso,
    'sitio_web': trampa,
  };

  @override
  List<Object?> get props => [
    slug,
    nombre,
    contacto,
    descripcion,
    colonia,
    aceptaAviso,
  ];
}

/// Contacto con un maestro **sin crear cuenta** (directorio público).
///
/// El número del maestro nunca viaja en las vistas públicas: solo se obtiene
/// el enlace `wa.me` cuando el visitante pulsa el botón, y únicamente si el
/// maestro lo autorizó.
class ContactoRepository {
  /// Crea el repositorio.
  const ContactoRepository(this._client);

  final SupabaseClient _client;

  /// Pide el enlace de WhatsApp del maestro [slug].
  Future<Result<Uri>> enlaceWhatsApp(String slug, {String? mensaje}) async {
    try {
      final r = await _client.functions.invoke(
        'contactar-whatsapp',
        body: {
          'slug': slug,
          if (mensaje != null && mensaje.trim().isNotEmpty) 'mensaje': mensaje,
        },
      );
      return Ok(Uri.parse((r.data as Map<String, dynamic>)['url'] as String));
    } on FunctionException catch (e) {
      return Err(_traducir(e));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Envía una solicitud de cotización.
  Future<Result<void>> solicitarCotizacion(SolicitudCotizacion s) async {
    final invalida = s.validar();
    if (invalida != null) return Err(invalida);
    try {
      await _client.functions.invoke('solicitar-cotizacion', body: s.toJson());
      return const Ok(null);
    } on FunctionException catch (e) {
      return Err(_traducir(e));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  Failure _traducir(FunctionException e) => switch (e.status) {
    404 => const ServerFailure(
      'Este maestro no recibe mensajes por este medio.',
      codigo: '404',
    ),
    429 => const ServerFailure(
      'Hiciste muchas solicitudes. Intenta de nuevo en una hora.',
      codigo: '429',
    ),
    400 => const ValidationFailure('Revisa los datos del formulario.'),
    _ => mapearError(e),
  };
}
