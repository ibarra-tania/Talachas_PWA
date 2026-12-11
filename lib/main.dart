import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/app.dart';
import 'app/sesion_notifier.dart';
import 'core/config/env.dart';
import 'core/di/injector.dart';
import 'core/network/servicio_conectividad.dart';
import 'core/telemetry/telemetria.dart';
import 'features/trabajos/data/background/segundo_plano.dart';

/// Mantiene activo el árbol de semántica en web durante toda la sesión.
// ignore: unused_element
SemanticsHandle? _semantica;

/// Punto de entrada único para Android, iOS y Web.
///
/// ```bash
/// flutter run --dart-define-from-file=.env               # móvil
/// flutter build web --release --dart-define-from-file=.env # PWA
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy(); // URLs limpias: /m/<slug> (necesario para WhatsApp)
  try {
    Env.validar();
  } on StateError catch (e) {
    // Sin esto la app se queda para siempre en el logo de Flutter y el motivo
    // solo aparece en logcat. Pasa al correr sin --dart-define-from-file=.env.
    runApp(_ConfiguracionFaltante(e.message));
    return;
  }

  if (kIsWeb) {
    // Flutter Web pinta en <canvas>; sin esto el árbol de accesibilidad solo
    // existe tras pulsar "Enable accessibility". Con él, lectores de pantalla y
    // la auditoría Lighthouse ven botones, encabezados y etiquetas reales.
    _semantica = SemanticsBinding.instance.ensureSemantics();
  }

  await Telemetria.iniciar(() async {
    await initializeDateFormatting('es_MX');
    await configurarDependencias();
    // La sonda de red no debe retrasar el primer frame (LCP / TBT en la PWA).
    unawaited(sl<ServicioConectividad>().iniciar());
    if (!kIsWeb) await SincronizacionSegundoPlano.registrar();
    await sl<SesionNotifier>().refrescarConsentimiento();
    runApp(const TalachasApp());
  });
}

/// Pantalla de desarrollo cuando el build no trae la configuración de Supabase.
class _ConfiguracionFaltante extends StatelessWidget {
  const _ConfiguracionFaltante(this.motivo);

  final String motivo;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xFFFAFAFA),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Esta compilación no trae la configuración de Supabase.\n\n'
                '$motivo\n\n'
                'Ejecútala con:\nflutter run --dart-define-from-file=.env',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, height: 1.5),
              ),
            ),
          ),
        ),
      );
}
