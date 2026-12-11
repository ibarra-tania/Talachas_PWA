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

@JS('talachas.push.status')
external JSString _estadoPush();

@JS('talachas.push.subscribe')
external JSPromise<JSString?> _subscribe(JSString vapidKey);

@JS('talachas.push.unsubscribe')
external JSPromise<JSString?> _unsubscribe();

@JS('talachas.sw.alHaberActualizacion')
external void _alHaberActualizacionSw(JSFunction fn);

@JS('talachas.sw.activarActualizacion')
external JSPromise<JSAny?> _activarActualizacionSw();

// Funciones expuestas por web/js/instalar.js.
@JS('talachas.instalar.estado')
external JSString _estadoInstalacion();

@JS('talachas.instalar.mostrar')
external JSPromise<JSString> _mostrarInstalacion();

@JS('talachas.instalar.alCambiar')
external void _alCambiarInstalacion(JSFunction fn);

@JS('talachas.instalar.plataforma')
external JSString _plataforma();

// Expuesta por web/js/imagen.js.
@JS('talachas.imagen.elegir')
external JSPromise<_ImagenJs?> _elegirImagen(JSNumber maxLado, JSNumber calidad);

extension type _ImagenJs._(JSObject _) implements JSObject {
  external JSUint8Array? get datos;
  external JSString? get tipo;
  external JSString? get error;
}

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
  Future<void> encolarConfirmacion(Map<String, Object?> operacion) => _enqueue(jsonEncode(operacion).toJS).toDart;

  @override
  Future<void> publicarSesion(String? accessToken) => _setSession(accessToken?.toJS).toDart;

  @override
  EstadoPermisoPush get estadoPermisoPush {
    try {
      return EstadoPermisoPush.desdeJs(_estadoPush().toDart);
    } on Object {
      return EstadoPermisoPush.noSoportado;
    }
  }

  @override
  Future<Map<String, String>?> suscribirPush(String vapidPublicKey) async {
    try {
      final r = await _subscribe(vapidPublicKey.toJS).toDart;
      if (r == null) return null;
      return (jsonDecode(r.toDart) as Map<String, dynamic>).cast<String, String>();
    } on Object {
      return null;
    }
  }

  @override
  Future<String?> desuscribirPush() async {
    try {
      final r = await _unsubscribe().toDart;
      return r?.toDart;
    } on Object {
      return null;
    }
  }

  @override
  void escucharActualizacionSw(void Function() alHaberActualizacion) {
    try {
      _alHaberActualizacionSw(alHaberActualizacion.toJS);
    } on Object {
      // Sin arranque.js: no hay notificaciones de SW.
    }
  }

  @override
  Future<void> aplicarActualizacionSw() async {
    try {
      await _activarActualizacionSw().toDart;
    } on Object {
      // Ignorado si no hay SW en espera.
    }
  }

  // Si instalar.js no cargó (caché vieja, bloqueador), no se ofrece instalar.
  @override
  EstadoInstalacion get estadoInstalacion {
    try {
      return EstadoInstalacion.desdeJs(_estadoInstalacion().toDart);
    } on Object {
      return EstadoInstalacion.noSoportada;
    }
  }

  @override
  Future<bool> instalarApp() async {
    try {
      return (await _mostrarInstalacion().toDart).toDart == 'aceptada';
    } on Object {
      return false;
    }
  }

  @override
  void escucharInstalacion(void Function() alCambiar) {
    try {
      _alCambiarInstalacion(alCambiar.toJS);
    } on Object {
      // Sin instalar.js: nada que escuchar.
    }
  }

  @override
  PlataformaVisitante get plataforma {
    try {
      return PlataformaVisitante.desdeJs(_plataforma().toDart);
    } on Object {
      return PlataformaVisitante.escritorio;
    }
  }

  @override
  Future<ImagenElegida?> elegirImagen({int maxLado = 512, double calidad = 0.85}) async {
    final r = await _elegirImagen(maxLado.toJS, calidad.toJS).toDart;
    if (r == null) return null;
    if (r.error != null) throw const FormatException('No se pudo leer la imagen');
    return ImagenElegida(r.datos!.toDart, r.tipo?.toDart ?? 'image/jpeg');
  }
}
