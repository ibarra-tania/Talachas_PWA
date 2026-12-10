import 'dart:async';

import '../../../../core/error/failures.dart';
import '../../../../core/error/mapeo_errores.dart';
import '../../../../core/error/result.dart';
import '../../../../core/platform/archivos.dart' as archivos;
import '../../domain/entities/foto_evidencia.dart';
import '../../domain/entities/fuente_foto.dart';
import '../../domain/entities/trabajo.dart';
import '../../domain/repositories/trabajo_repository.dart';
import '../datasources/local_database_service.dart';
import '../datasources/trabajo_remote_datasource.dart';

/// Implementación offline-first de [TrabajoRepository].
///
/// Escribe exclusivamente en SQLite; la subida la hace la cola. Así la
/// experiencia es idéntica con o sin señal y la latencia percibida es ~0.
///
/// Lecturas que necesitan la nube (estado de verificación y fotos ya subidas)
/// degradan con elegancia: sin red se conserva lo último conocido.
class TrabajoRepositoryImpl implements TrabajoRepository {
  /// Crea el repositorio. [remoto] es opcional para pruebas puramente locales.
  TrabajoRepositoryImpl(
    this._local, {
    TrabajoRemoteDataSource? remoto,
    bool Function(String ruta)? existeArchivo,
    DateTime Function()? reloj,
  }) : _remoto = remoto,
       _existe = existeArchivo ?? archivos.existeArchivo,
       _reloj = reloj ?? DateTime.now;

  final LocalDatabaseService _local;
  final TrabajoRemoteDataSource? _remoto;
  final bool Function(String ruta) _existe;
  final DateTime Function() _reloj;

  /// Las URL se firman por 1 h; se reutilizan 50 min para que la caché de
  /// imágenes de Flutter acierte y no se pidan firmas en cada redibujado.
  static const _vigenciaCache = Duration(minutes: 50);
  final _urlsFirmadas = <String, ({String url, DateTime vence})>{};

  @override
  Future<Result<Trabajo>> registrarOffline(Trabajo trabajo) async {
    try {
      await _local.insertarTrabajoConFotos(trabajo);
      return Ok(trabajo.copyWith(estadoSync: EstadoSync.pendiente));
    } on Object {
      return const Err(CacheFailure());
    }
  }

  @override
  Stream<List<Trabajo>> observarMisTrabajos() async* {
    yield await _local.obtenerTrabajos();
    await for (final _ in _local.cambios) {
      yield await _local.obtenerTrabajos();
    }
  }

  @override
  Stream<Trabajo?> observarTrabajo(String id) async* {
    yield await _local.obtenerTrabajo(id);
    await for (final _ in _local.cambios) {
      yield await _local.obtenerTrabajo(id);
    }
  }

  @override
  Future<Result<int>> refrescarEstados() async {
    final remoto = _remoto;
    if (remoto == null || remoto.uidActual == null) return const Ok(0);
    try {
      final subidos = (await _local.obtenerTrabajos())
          .where((t) => t.estadoSync == EstadoSync.sincronizado)
          .toList();
      if (subidos.isEmpty) return const Ok(0);
      final enServidor = await remoto.estados([for (final t in subidos) t.id]);
      var cambios = 0;
      for (final t in subidos) {
        final estadoDb = enServidor[t.id];
        if (estadoDb != null && EstadoTrabajo.desdeDb(estadoDb) != t.estado) {
          await _local.actualizarEstado(t.id, estadoDb);
          cambios++;
        }
      }
      return Ok(cambios);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  @override
  Future<Map<String, FuenteFoto>> fuentesFotos(
    List<FotoEvidencia> fotos,
  ) async {
    final resultado = <String, FuenteFoto>{};
    final porFirmar = <String, String>{}; // fotoId → ruta remota
    final uid = _remoto?.uidActual;
    final ahora = _reloj();

    for (final f in fotos) {
      if (_existe(f.rutaLocal)) {
        resultado[f.id] = FotoLocal(f.rutaLocal);
        continue;
      }
      if (uid == null) {
        resultado[f.id] = const FotoNoDisponible();
        continue;
      }
      final ruta = f.rutaRemota(uid);
      final enCache = _urlsFirmadas[ruta];
      if (enCache != null && enCache.vence.isAfter(ahora)) {
        resultado[f.id] = FotoRemota(enCache.url);
      } else {
        porFirmar[f.id] = ruta;
      }
    }

    if (porFirmar.isNotEmpty) {
      Map<String, String> firmadas;
      try {
        firmadas = await _remoto!.firmarFotos(porFirmar.values.toList());
      } on Object {
        firmadas = const {};
      }
      for (final MapEntry(key: fotoId, value: ruta) in porFirmar.entries) {
        final url = firmadas[ruta];
        if (url == null) {
          resultado[fotoId] = const FotoNoDisponible();
        } else {
          _urlsFirmadas[ruta] = (url: url, vence: ahora.add(_vigenciaCache));
          resultado[fotoId] = FotoRemota(url);
        }
      }
    }
    return resultado;
  }
}
