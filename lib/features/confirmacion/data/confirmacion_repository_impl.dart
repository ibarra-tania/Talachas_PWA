import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/error/failures.dart';
import '../../../core/error/mapeo_errores.dart';
import '../../../core/error/result.dart';
import '../../../core/platform/puente_web.dart';
import '../domain/entities/confirmacion_qr.dart';
import '../domain/repositories/confirmacion_repository.dart';

/// Implementación con Supabase RPC + Edge Function + Realtime.
class ConfirmacionRepositoryImpl implements ConfirmacionRepository {
  /// Crea el repositorio.
  ConfirmacionRepositoryImpl(this._client, this._puente, {bool? esWeb})
    : _esWeb = esWeb ?? kIsWeb;

  final SupabaseClient _client;
  final PuenteWeb _puente;
  final bool _esWeb;

  @override
  Future<Result<ConfirmacionQr>> generar(String trabajoId) async {
    try {
      final fila = await _client
          .rpc<List<dynamic>>(
            'generar_qr_confirmacion',
            params: {'p_trabajo_id': trabajoId},
          )
          .single();
      return Ok(
        ConfirmacionQr(
          trabajoId: trabajoId,
          token: fila['token'] as String,
          otp: fila['otp'] as String,
          expiraEn: DateTime.parse(fila['expira_en'] as String),
        ),
      );
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  @override
  Stream<DateTime> observarConfirmacion(String trabajoId) {
    RealtimeChannel? canal;
    late final StreamController<DateTime> ctrl;
    ctrl = StreamController<DateTime>(
      onListen: () async {
        canal = _client
            .channel('qr:$trabajoId')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'confirmaciones_qr',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'trabajo_id',
                value: trabajoId,
              ),
              callback: (payload) {
                final usado = payload.newRecord['usado_en'];
                if (usado is String && !ctrl.isClosed)
                  ctrl.add(DateTime.parse(usado));
              },
            )
            .subscribe();
        // Por si se confirmó mientras no estábamos suscritos.
        try {
          final fila = await _client
              .from('confirmaciones_qr')
              .select('usado_en')
              .eq('trabajo_id', trabajoId)
              .maybeSingle();
          final usado = fila?['usado_en'];
          if (usado is String && !ctrl.isClosed)
            ctrl.add(DateTime.parse(usado));
        } on Object {
          // Sin red: Realtime avisará al reconectar.
        }
      },
      onCancel: () async {
        if (canal != null) await _client.removeChannel(canal!);
      },
    );
    return ctrl.stream;
  }

  @override
  Future<Result<RespuestaConfirmacion>> confirmarConToken(String token) =>
      _confirmar({'token': token});

  @override
  Future<Result<RespuestaConfirmacion>> confirmarConOtp({
    required String slug,
    required String otp,
  }) => _confirmar({'slug': slug, 'otp': otp});

  Future<Result<RespuestaConfirmacion>> _confirmar(
    Map<String, String> cuerpo,
  ) async {
    if (_client.auth.currentSession == null)
      return const Err(AuthFailure('Inicia sesión para confirmar.'));
    try {
      final r = await _client.functions.invoke(
        'confirmar-servicio',
        body: cuerpo,
      );
      return Ok(
        RespuestaConfirmacion.desdeJson(r.data as Map<String, dynamic>),
      );
    } on FunctionException catch (e) {
      // 4xx de negocio: el cuerpo trae el estado.
      final detalles = e.details;
      if (detalles is Map<String, dynamic> && detalles['estado'] is String) {
        return Ok(RespuestaConfirmacion.desdeJson(detalles));
      }
      return Err(mapearError(e));
    } on Object catch (e) {
      final fallo = mapearError(e);
      if (fallo is NetworkFailure && _esWeb) {
        // Outbox en IndexedDB + Background Sync: el SW la enviará aunque se cierre la pestaña.
        await _puente.encolarConfirmacion({
          'url': '${Env.supabaseUrl}/functions/v1/confirmar-servicio',
          'body': cuerpo,
          'creado_en': DateTime.now().toUtc().toIso8601String(),
        });
        return const Ok(RespuestaConfirmacion(ResultadoConfirmacion.encolado));
      }
      return Err(fallo);
    }
  }

  @override
  Future<Result<void>> publicarResena({
    required String trabajoId,
    required int calificacion,
    String? comentario,
  }) async {
    try {
      await _client.from('resenas').insert({
        'trabajo_id': trabajoId,
        'calificacion': calificacion,
        if (comentario != null && comentario.isNotEmpty)
          'comentario': comentario,
      });
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }
}
