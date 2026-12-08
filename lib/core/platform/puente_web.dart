/// Puente entre Dart y las APIs del navegador que Flutter no expone:
/// bandeja de salida en IndexedDB + Background Sync, sesión para el Service
/// Worker y suscripción Web Push.
///
/// Se resuelve por import condicional: en móvil es un no-op.
library;

export 'puente_web_stub.dart' if (dart.library.js_interop) 'puente_web_js.dart';
