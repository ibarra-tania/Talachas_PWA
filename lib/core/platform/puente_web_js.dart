import 'dart:convert';
import 'dart:js_interop';

import 'puente_web_contrato.dart';

export 'puente_web_contrato.dart';

// Funciones expuestas por web/js/outbox.js en `window.talachas`.
@JS('talachas.outbox.enqueue')
external JSPromise<JSAny?> _enqueue(JSString json);

@JS('talachas.outbox.setSession')
external JSPromise<JSAny?> _setSession(JSString? token);

@JS('talachas.outbox.supportsSync')
external JSBoolean _supportsSync();

@JS('talachas.push.subscribe')
external JSPromise<JSString?> _subscribe(JSString vapidKey);

/// Implementación con `dart:js_interop` (compatible con dart2js y dart2wasm).
PuenteWeb crearPuenteWeb() => _PuenteJs();

class _PuenteJs implements PuenteWeb {
  @override
  bool get soportaBackgroundSync {
    try {
      return _supportsSync().toDart;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> encolarConfirmacion(Map<String, Object?> operacion) =>
      _enqueue(jsonEncode(operacion).toJS).toDart;

  @override
  Future<void> publicarSesion(String? accessToken) => _setSession(accessToken?.toJS).toDart;

  @override
  Future<Map<String, String>?> suscribirPush(String vapidPublicKey) async {
    final r = await _subscribe(vapidPublicKey.toJS).toDart;
    if (r == null) return null;
    return (jsonDecode(r.toDart) as Map<String, dynamic>).cast<String, String>();
  }
}
