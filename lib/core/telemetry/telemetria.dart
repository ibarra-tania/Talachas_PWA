import 'dart:async';

import 'package:sentry_flutter/sentry_flutter.dart';

import '../config/env.dart';

/// Configuración de Sentry con filtrado de datos personales (LFPDPPP).
///
/// Nunca salen del dispositivo: usuario, IP, teléfonos, correos ni
/// coordenadas. Se eliminan antes de enviar el evento.
abstract final class Telemetria {
  static final _telefono = RegExp(r'\+?\d[\d\s-]{8,}\d');
  static final _correo = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+');
  static final _coordenada = RegExp(r'-?\d{1,3}\.\d{4,}');

  /// Inicializa Sentry (si hay DSN) y ejecuta [appRunner].
  static Future<void> iniciar(FutureOr<void> Function() appRunner) async {
    if (Env.sentryDsn.isEmpty) {
      await appRunner();
      return;
    }
    await SentryFlutter.init(
      (o) {
        o.dsn = Env.sentryDsn;
        o.environment = Env.appEnv;
        o.sendDefaultPii = false;
        o.tracesSampleRate = Env.appEnv == 'prod' ? 0.2 : 1.0;
        o.beforeSend = (event, hint) => limpiar(event);
        o.beforeBreadcrumb = (crumb, hint) {
          if (crumb == null) return null;
          crumb.message = crumb.message == null ? null : depurar(crumb.message!);
          return crumb;
        };
      },
      appRunner: appRunner,
    );
  }

  /// Quita datos personales del [event].
  static SentryEvent limpiar(SentryEvent event) {
    event.user = null;
    event.request = null;
    final msg = event.message;
    if (msg != null) {
      event.message = SentryMessage(depurar(msg.formatted), template: msg.template);
    }
    return event;
  }

  /// Reemplaza teléfonos, correos y coordenadas por marcadores.
  static String depurar(String texto) => texto
      .replaceAll(_correo, '[correo]')
      .replaceAll(_coordenada, '[coord]')
      .replaceAll(_telefono, '[tel]');

  /// Reporta un error manejado.
  static Future<void> reportar(Object error, StackTrace stack) async {
    if (Env.sentryDsn.isEmpty) return;
    await Sentry.captureException(error, stackTrace: stack);
  }
}
