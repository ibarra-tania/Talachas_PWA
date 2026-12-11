import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/error/result.dart';
import '../core/platform/puente_web.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/privacidad/privacidad_repository.dart';

/// Estado global de sesión que el router escucha (`refreshListenable`).
///
/// Combina "¿hay sesión?" con "¿falta aceptar el aviso vigente?" para que
/// las redirecciones sean declarativas y no dependan de cada pantalla.
class SesionNotifier extends ChangeNotifier {
  /// Crea el notificador.
  SesionNotifier(this._auth, this._privacidad, this._puente) {
    _sub = _auth.cambiosDeToken.listen((token) async {
      await _puente.publicarSesion(
        token,
      ); // el Service Worker usa el JWT vigente
      await refrescarConsentimiento();
    });
  }

  final AuthRepository _auth;
  final PrivacidadRepository _privacidad;
  final PuenteWeb _puente;
  late final StreamSubscription<String?> _sub;

  bool _requiereConsentimiento = false;

  /// Hay sesión activa.
  bool get autenticado => _auth.autenticado;

  /// El usuario debe aceptar (de nuevo) el aviso antes de continuar.
  bool get requiereConsentimiento => autenticado && _requiereConsentimiento;

  /// Consulta al servidor si la última decisión corresponde al aviso vigente.
  Future<void> refrescarConsentimiento() async {
    if (!autenticado) {
      _requiereConsentimiento = false;
    } else {
      final r = await _privacidad.requiereAceptacion();
      // Sin red se conserva el último valor conocido (no bloquear offline).
      if (r case Ok(:final value)) _requiereConsentimiento = value;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_sub.cancel());
    super.dispose();
  }
}
