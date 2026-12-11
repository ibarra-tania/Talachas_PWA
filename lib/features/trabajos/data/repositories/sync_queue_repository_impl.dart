import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../../../../core/error/failures.dart';
import '../../../../core/error/mapeo_errores.dart';
import '../../domain/entities/reporte_sync.dart';
import '../../domain/repositories/sync_queue_repository.dart';
import '../datasources/local_database_service.dart';
import '../datasources/trabajo_remote_datasource.dart';
import '../models/trabajo_dto.dart';

/// Lector de bytes de una foto local (inyectable para pruebas).
typedef LectorArchivo = Future<Uint8List> Function(String ruta);

/// Borrado de archivo local tras sincronizar (inyectable para pruebas).
typedef BorradorArchivo = Future<void> Function(String ruta);

/// Motor de sincronización: drena `sync_queue` hacia Supabase.
///
/// Orden por trabajo (cada paso es idempotente):
/// 1. Subir a Storage cada foto aún no subida y marcarla en SQLite.
/// 2. `upsert` del trabajo (ON CONFLICT DO NOTHING).
/// 3. `upsert` de las filas de fotos.
/// 4. Sacar de la cola y borrar los JPEG locales.
///
/// Si falla a mitad, el reintento retoma donde quedó (fotos ya subidas se
/// omiten) y el servidor ignora duplicados: **cero duplicados por diseño**.
class SyncQueueRepositoryImpl implements SyncQueueRepository {
  /// Crea el repositorio.
  SyncQueueRepositoryImpl({
    required LocalDatabaseService local,
    required TrabajoRemoteDataSource remoto,
    required LectorArchivo leerArchivo,
    required BorradorArchivo borrarArchivo,
    DateTime Function()? reloj,
    Random? azar,
    this.maxIntentos = 10,
  }) : _local = local,
       _remoto = remoto,
       _leer = leerArchivo,
       _borrar = borrarArchivo,
       _reloj = reloj ?? DateTime.now,
       _azar = azar ?? Random();

  final LocalDatabaseService _local;
  final TrabajoRemoteDataSource _remoto;
  final LectorArchivo _leer;
  final BorradorArchivo _borrar;
  final DateTime Function() _reloj;
  final Random _azar;

  /// Intentos antes de marcar el trabajo como `fallido`.
  final int maxIntentos;

  /// Evita dos pasadas simultáneas dentro del mismo isolate.
  Future<ReporteSync>? _enCurso;

  @override
  Future<int> contarPendientes() => _local.contarPendientes();

  @override
  Stream<int> observarPendientes() async* {
    yield await _local.contarPendientes();
    await for (final _ in _local.cambios) {
      yield await _local.contarPendientes();
    }
  }

  @override
  Future<ReporteSync> procesarCola({int maxElementos = 20}) {
    return _enCurso ??= _procesar(maxElementos).whenComplete(() => _enCurso = null);
  }

  Future<ReporteSync> _procesar(int maxElementos) async {
    final uid = _remoto.uidActual;
    if (uid == null) {
      // Sin sesión no se puede firmar nada: se reintenta al iniciar sesión.
      return ReporteSync(restantes: await _local.contarPendientes());
    }

    final (:reclamados, :omitidos) = await _local.reclamarListos(limite: maxElementos, ahora: _reloj());
    var enviados = 0, fallidos = 0;

    for (var i = 0; i < reclamados.length; i++) {
      final elemento = reclamados[i];
      try {
        await _enviarTrabajo(elemento, uid);
        enviados++;
      } on Object catch (e) {
        fallidos++;
        final fallo = mapearError(e);
        final intentos = elemento.intentos + 1;
        // Un error de validación/permiso no se arregla reintentando rápido.
        final permanente = fallo is ServerFailure && fallo.codigo == '42501';
        await _local.registrarFallo(
          elemento,
          error: '${fallo.runtimeType}: ${fallo.mensaje}',
          proximoIntento: _reloj().add(calcularBackoff(intentos)),
          agotado: permanente || intentos >= maxIntentos,
        );
        if (fallo is NetworkFailure || fallo is AuthFailure) {
          // No insistir sin red/sesión; el resto se libera sin contar intento.
          await _local.liberar(reclamados.sublist(i + 1));
          break;
        }
      }
    }

    return ReporteSync(
      enviados: enviados,
      fallidos: fallidos,
      omitidos: omitidos,
      restantes: await _local.contarPendientes(),
    );
  }

  Future<void> _enviarTrabajo(ElementoCola elemento, String uid) async {
    final trabajo = await _local.obtenerTrabajo(elemento.entidadId);
    if (trabajo == null) {
      await _local.completar(elemento); // huérfano: nada que enviar
      return;
    }

    // En paralelo: 5 fotos tardan lo que tarda la más lenta, no la suma.
    // Cada una se marca al terminar, así un fallo parcial no repite las demás.
    await Future.wait([
      for (final foto in trabajo.fotos.where((f) => !f.subida))
        () async {
          final bytes = await _leer(foto.rutaLocal);
          await _remoto.subirFoto(ruta: foto.rutaRemota(uid), bytes: bytes);
          await _local.marcarFotoSubida(foto.id);
        }(),
    ]);

    await _remoto.upsertTrabajo(TrabajoDto.fromEntity(trabajo, trabajadorId: uid));
    await _remoto.upsertFotos([for (final f in trabajo.fotos) FotoDto.fromEntity(f, trabajadorId: uid)]);
    await _local.completar(elemento);

    for (final f in trabajo.fotos) {
      await _borrar(f.rutaLocal);
    }
  }

  /// Backoff exponencial con "full jitter": `rand(0, min(30 min, 5 s · 2^n))`.
  ///
  /// El jitter evita que muchos dispositivos que recuperan señal a la vez
  /// (p. ej. al salir de un sótano) saturen el backend al mismo tiempo.
  Duration calcularBackoff(int intentos) {
    const base = 5, tope = 30 * 60;
    final techo = min(tope, base * pow(2, intentos - 1).toInt());
    final segundos = max(base, (_azar.nextDouble() * techo).round());
    return Duration(seconds: segundos);
  }
}
