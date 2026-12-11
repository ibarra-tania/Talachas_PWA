import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import 'estado_red.dart';

/// Detecta conectividad REAL combinando `connectivity_plus` con una sonda
/// ligera al endpoint de salud de Supabase.
///
/// `connectivity_plus` solo informa si hay una interfaz (Wi-Fi/datos); en obra
/// es común tener "una rayita" sin internet. La sonda evita disparar la
/// sincronización en falso y agotar reintentos.
class ServicioConectividad {
  /// Crea el servicio. [sondaUrl] debe responder rápido y sin autenticación.
  ServicioConectividad({
    required Uri sondaUrl,
    required String anonKey,
    Connectivity? connectivity,
    http.Client? httpClient,
    this.timeoutSonda = const Duration(seconds: 3),
  }) : _sondaUrl = sondaUrl,
       _anonKey = anonKey,
       _connectivity = connectivity ?? Connectivity(),
       _http = httpClient ?? http.Client();

  final Uri _sondaUrl;
  final String _anonKey;
  final Connectivity _connectivity;
  final http.Client _http;

  /// Tiempo máximo de la sonda.
  final Duration timeoutSonda;

  final _controller = StreamController<EstadoRed>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  EstadoRed _actual = EstadoRed.sinConexion;
  bool _evaluadoAlMenosUnaVez = false;

  /// Último estado conocido.
  EstadoRed get actual => _actual;

  /// Cambios de estado (sin repetidos consecutivos).
  Stream<EstadoRed> get cambios => _controller.stream;

  /// Empieza a escuchar la red y emite el estado inicial.
  Future<void> iniciar() async {
    _sub ??= _connectivity.onConnectivityChanged.listen(_evaluar);
    await _evaluar(await _connectivity.checkConnectivity());
  }

  /// Fuerza una nueva evaluación (p. ej. al volver la app a primer plano).
  Future<EstadoRed> reevaluar() async {
    await _evaluar(await _connectivity.checkConnectivity());
    return _actual;
  }

  Future<void> _evaluar(List<ConnectivityResult> resultados) async {
    final hayInterfaz = resultados.any((r) => r != ConnectivityResult.none);
    final nuevo = hayInterfaz && await _sondear()
        ? EstadoRed.enLinea
        : EstadoRed.sinConexion;
    if (nuevo != _actual || !_evaluadoAlMenosUnaVez) {
      _evaluadoAlMenosUnaVez = true;
      _actual = nuevo;
      _controller.add(nuevo);
    }
  }

  Future<bool> _sondear() async {
    try {
      final r = await _http
          .get(_sondaUrl, headers: {'apikey': _anonKey})
          .timeout(timeoutSonda);
      return r.statusCode < 500;
    } on Object {
      return false;
    }
  }

  /// Libera recursos.
  Future<void> dispose() async {
    await _sub?.cancel();
    await _controller.close();
  }
}
