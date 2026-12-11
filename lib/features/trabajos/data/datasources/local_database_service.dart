import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/foto_evidencia.dart';
import '../../domain/entities/geo_sello.dart';
import '../../domain/entities/trabajo.dart';
import '../models/trabajo_dto.dart';

/// Elemento reclamado de la cola `sync_queue`.
class ElementoCola {
  /// Crea un elemento.
  const ElementoCola({
    required this.id,
    required this.entidad,
    required this.entidadId,
    required this.intentos,
  });

  /// Id autoincremental de la fila.
  final int id;

  /// Tipo de entidad (`trabajo`).
  final String entidad;

  /// Id de la entidad (UUID del trabajo).
  final String entidadId;

  /// Intentos fallidos previos.
  final int intentos;
}

/// Base de datos SQLite del dispositivo: la **fuente de verdad** offline.
///
/// Tablas:
/// * `trabajos_local` / `fotos_local`: espejo local con estado de sincronización.
/// * `sync_queue`: bandeja de salida (Outbox) con backoff y arrendamiento.
///
/// Toda escritura de negocio ocurre en una transacción junto con su elemento
/// de cola, así nunca queda un trabajo guardado sin encolar (atomicidad).
class LocalDatabaseService {
  LocalDatabaseService._(this._db);

  final Database _db;
  final _cambios = StreamController<void>.broadcast();

  /// Versión del esquema local (incrementar al migrar).
  static const int version = 1;

  /// Abre (o crea) la base. [factory] y [ruta] permiten usar `sqflite_common_ffi`
  /// en memoria durante las pruebas.
  static Future<LocalDatabaseService> abrir({
    DatabaseFactory? factory,
    String? ruta,
  }) async {
    final f = factory ?? databaseFactory;
    final destino = ruta ?? p.join(await f.getDatabasesPath(), 'talachas.db');
    final db = await f.openDatabase(
      destino,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) => _crearEsquema(db),
      ),
    );
    return LocalDatabaseService._(db);
  }

  static Future<void> _crearEsquema(Database db) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE trabajos_local (
          id            TEXT PRIMARY KEY,
          titulo        TEXT NOT NULL,
          descripcion   TEXT,
          oficio        TEXT NOT NULL,
          colonia       TEXT,
          municipio     TEXT,
          latitud       REAL NOT NULL,
          longitud      REAL NOT NULL,
          precision_m   REAL NOT NULL,
          capturado_en  TEXT NOT NULL,
          estado        TEXT NOT NULL DEFAULT 'pendiente_confirmacion',
          estado_sync   TEXT NOT NULL DEFAULT 'pendiente',
          creado_en     INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE fotos_local (
          id            TEXT PRIMARY KEY,
          trabajo_id    TEXT NOT NULL REFERENCES trabajos_local(id) ON DELETE CASCADE,
          etapa         TEXT NOT NULL,
          ruta_local    TEXT NOT NULL,
          sha256        TEXT NOT NULL,
          phash_hex     TEXT NOT NULL,
          tamano_bytes  INTEGER NOT NULL,
          latitud       REAL NOT NULL,
          longitud      REAL NOT NULL,
          precision_m   REAL NOT NULL,
          capturado_en  TEXT NOT NULL,
          subida        INTEGER NOT NULL DEFAULT 0
        )''')
      ..execute('''
        CREATE TABLE sync_queue (
          id               INTEGER PRIMARY KEY AUTOINCREMENT,
          entidad          TEXT NOT NULL,
          entidad_id       TEXT NOT NULL UNIQUE,
          intentos         INTEGER NOT NULL DEFAULT 0,
          ultimo_error     TEXT,
          proximo_intento  INTEGER NOT NULL,
          arrendado_hasta  INTEGER,
          creado_en        INTEGER NOT NULL
        )''')
      ..execute('CREATE INDEX idx_fotos_trabajo ON fotos_local(trabajo_id)')
      ..execute('CREATE INDEX idx_cola_listos ON sync_queue(proximo_intento)');
    await batch.commit(noResult: true);
  }

  /// Notifica cada vez que cambia algo relevante para la UI.
  Stream<void> get cambios => _cambios.stream;

  // ---------------------------------------------------------------------------
  // Trabajos
  // ---------------------------------------------------------------------------

  /// Guarda el trabajo, sus fotos y su elemento de cola en UNA transacción.
  Future<void> insertarTrabajoConFotos(Trabajo t, {DateTime? ahora}) async {
    final ms = (ahora ?? DateTime.now()).millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      await txn.insert('trabajos_local', {
        'id': t.id,
        'titulo': t.titulo,
        'descripcion': t.descripcion,
        'oficio': t.oficio,
        'colonia': t.colonia,
        'municipio': t.municipio,
        ...t.sello.toColumnas(),
        'estado_sync': EstadoSync.pendiente.name,
        'creado_en': ms,
      });
      for (final f in t.fotos) {
        await txn.insert('fotos_local', {
          'id': f.id,
          'trabajo_id': t.id,
          'etapa': f.etapa.name,
          'ruta_local': f.rutaLocal,
          'sha256': f.sha256,
          'phash_hex': f.phashHex,
          'tamano_bytes': f.tamanoBytes,
          ...f.sello.toColumnas(),
          'subida': 0,
        });
      }
      await txn.insert('sync_queue', {
        'entidad': 'trabajo',
        'entidad_id': t.id,
        'proximo_intento': ms,
        'creado_en': ms,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
    _cambios.add(null);
  }

  /// Todos los trabajos locales con sus fotos, más recientes primero.
  Future<List<Trabajo>> obtenerTrabajos() async {
    final filas = await _db.query('trabajos_local', orderBy: 'creado_en DESC');
    return Future.wait(filas.map(_trabajoDesdeFila));
  }

  /// Un trabajo por id o `null`.
  Future<Trabajo?> obtenerTrabajo(String id) async {
    final filas = await _db.query(
      'trabajos_local',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return filas.isEmpty ? null : _trabajoDesdeFila(filas.first);
  }

  Future<Trabajo> _trabajoDesdeFila(Map<String, Object?> r) async {
    final fotos = await _db.query(
      'fotos_local',
      where: 'trabajo_id = ?',
      whereArgs: [r['id']],
    );
    return Trabajo(
      id: r['id']! as String,
      titulo: r['titulo']! as String,
      descripcion: r['descripcion'] as String?,
      oficio: r['oficio']! as String,
      colonia: r['colonia'] as String?,
      municipio: r['municipio'] as String?,
      sello: _sello(r),
      estado: EstadoTrabajo.desdeDb(r['estado']! as String),
      estadoSync: EstadoSync.values.byName(r['estado_sync']! as String),
      fotos: [
        for (final f in fotos)
          FotoEvidencia(
            id: f['id']! as String,
            trabajoId: f['trabajo_id']! as String,
            etapa: EtapaFoto.values.byName(f['etapa']! as String),
            rutaLocal: f['ruta_local']! as String,
            sha256: f['sha256']! as String,
            phashHex: f['phash_hex']! as String,
            tamanoBytes: f['tamano_bytes']! as int,
            sello: _sello(f),
            subida: f['subida'] == 1,
          ),
      ],
    );
  }

  static GeoSello _sello(Map<String, Object?> r) => GeoSello(
    latitud: (r['latitud']! as num).toDouble(),
    longitud: (r['longitud']! as num).toDouble(),
    precisionM: (r['precision_m']! as num).toDouble(),
    capturadoEn: DateTime.parse(r['capturado_en']! as String),
  );

  /// Actualiza el estado de verificación reportado por el servidor.
  Future<void> actualizarEstado(String trabajoId, String estadoDb) async {
    await _db.update(
      'trabajos_local',
      {'estado': estadoDb},
      where: 'id = ?',
      whereArgs: [trabajoId],
    );
    _cambios.add(null);
  }

  /// Marca que el archivo de una foto ya está en Storage (no se vuelve a subir).
  Future<void> marcarFotoSubida(String fotoId) => _db.update(
    'fotos_local',
    {'subida': 1},
    where: 'id = ?',
    whereArgs: [fotoId],
  );

  // ---------------------------------------------------------------------------
  // Cola
  // ---------------------------------------------------------------------------

  /// Reclama hasta [limite] elementos listos con un arrendamiento de [arriendo].
  ///
  /// El `UPDATE … WHERE arrendado_hasta IS NULL OR < ahora` es atómico en
  /// SQLite: si el worker en segundo plano (otro isolate, otra conexión) ya lo
  /// tomó, `rowsAffected` es 0 y el elemento se omite.
  Future<({List<ElementoCola> reclamados, int omitidos})> reclamarListos({
    required int limite,
    required DateTime ahora,
    Duration arriendo = const Duration(minutes: 2),
  }) async {
    final ms = ahora.millisecondsSinceEpoch;
    final candidatos = await _db.query(
      'sync_queue',
      where: 'proximo_intento <= ? AND (arrendado_hasta IS NULL OR arrendado_hasta < ?)',
      whereArgs: [ms, ms],
      orderBy: 'creado_en ASC',
      limit: limite,
    );
    final reclamados = <ElementoCola>[];
    var omitidos = 0;
    for (final c in candidatos) {
      final n = await _db.rawUpdate(
        'UPDATE sync_queue SET arrendado_hasta = ? WHERE id = ? AND (arrendado_hasta IS NULL OR arrendado_hasta < ?)',
        [ms + arriendo.inMilliseconds, c['id'], ms],
      );
      if (n == 1) {
        reclamados.add(
          ElementoCola(
            id: c['id']! as int,
            entidad: c['entidad']! as String,
            entidadId: c['entidad_id']! as String,
            intentos: c['intentos']! as int,
          ),
        );
        await _db.update(
          'trabajos_local',
          {'estado_sync': EstadoSync.enviando.name},
          where: 'id = ?',
          whereArgs: [c['entidad_id']],
        );
      } else {
        omitidos++;
      }
    }
    if (reclamados.isNotEmpty) _cambios.add(null);
    return (reclamados: reclamados, omitidos: omitidos);
  }

  /// Elimina el elemento de la cola y marca el trabajo como sincronizado.
  Future<void> completar(ElementoCola e) async {
    await _db.transaction((txn) async {
      await txn.delete('sync_queue', where: 'id = ?', whereArgs: [e.id]);
      await txn.update(
        'trabajos_local',
        {'estado_sync': EstadoSync.sincronizado.name},
        where: 'id = ?',
        whereArgs: [e.entidadId],
      );
    });
    _cambios.add(null);
  }

  /// Registra un fallo, libera el arrendamiento y programa el reintento.
  /// Con [agotado] el trabajo pasa a `fallido` (visible para el usuario).
  Future<void> registrarFallo(
    ElementoCola e, {
    required String error,
    required DateTime proximoIntento,
    required bool agotado,
  }) async {
    await _db.transaction((txn) async {
      await txn.update(
        'sync_queue',
        {
          'intentos': e.intentos + 1,
          'ultimo_error': error.length > 300 ? error.substring(0, 300) : error,
          'proximo_intento': proximoIntento.millisecondsSinceEpoch,
          'arrendado_hasta': null,
        },
        where: 'id = ?',
        whereArgs: [e.id],
      );
      await txn.update(
        'trabajos_local',
        {
          'estado_sync':
              (agotado ? EstadoSync.fallido : EstadoSync.pendiente).name,
        },
        where: 'id = ?',
        whereArgs: [e.entidadId],
      );
    });
    _cambios.add(null);
  }

  /// Devuelve a la cola elementos reclamados que no se intentaron.
  Future<void> liberar(List<ElementoCola> elementos) async {
    if (elementos.isEmpty) return;
    final batch = _db.batch();
    for (final e in elementos) {
      batch
        ..update(
          'sync_queue',
          {'arrendado_hasta': null},
          where: 'id = ?',
          whereArgs: [e.id],
        )
        ..update(
          'trabajos_local',
          {'estado_sync': EstadoSync.pendiente.name},
          where: 'id = ?',
          whereArgs: [e.entidadId],
        );
    }
    await batch.commit(noResult: true);
    _cambios.add(null);
  }

  /// Reprograma de inmediato los fallidos (acción manual "Reintentar").
  Future<void> reintentarFallidos({DateTime? ahora}) async {
    final ms = (ahora ?? DateTime.now()).millisecondsSinceEpoch;
    await _db.update('sync_queue', {
      'proximo_intento': ms,
      'intentos': 0,
      'arrendado_hasta': null,
    });
    await _db.update(
      'trabajos_local',
      {'estado_sync': EstadoSync.pendiente.name},
      where: 'estado_sync = ?',
      whereArgs: [EstadoSync.fallido.name],
    );
    _cambios.add(null);
  }

  /// Elementos en la cola.
  Future<int> contarPendientes() async =>
      Sqflite.firstIntValue(
        await _db.rawQuery('SELECT COUNT(*) FROM sync_queue'),
      ) ??
      0;

  /// Cierra la conexión.
  Future<void> cerrar() async {
    await _cambios.close();
    await _db.close();
  }
}
