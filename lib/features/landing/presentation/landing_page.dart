import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/sesion_notifier.dart';
import '../../../core/di/injector.dart';
import '../../../core/theme/breakpoints.dart';
import '../../../core/ui/web/estructura_web.dart';
import '../../descarga/presentation/descarga.dart';
import 'secciones/hero.dart';
import 'secciones/secciones.dart';

/// Portada pública de la web (`/`).
///
/// Orden: qué es y buscar ya (hero) → qué ofrece a cada quien → cómo
/// funciona → por qué confiar → invitación a maestros. `/descargar` abre la
/// misma página con las opciones de descarga (destino del QR de escritorio).
class LandingPage extends StatefulWidget {
  /// Crea la portada.
  const LandingPage({super.key, this.abrirDescarga = false});

  /// Muestra las opciones de descarga al abrir.
  final bool abrirDescarga;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _comoFunciona = GlobalKey();
  final _seguridad = GlobalKey();
  final _maestros = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.abrirDescarga) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) mostrarOpcionesDescarga(context);
      });
    }
  }

  void _ir(GlobalKey llave) {
    final ctx = llave.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: context.sinAnimaciones
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sesion = sl<SesionNotifier>();
    final compacto = context.claseTamano == ClaseTamano.compacta;
    return Scaffold(
      body: Column(
        children: [
          ListenableBuilder(
            listenable: sesion,
            builder: (context, _) => EncabezadoWeb(
              enlaces: [
                EnlaceNav('Cómo funciona', () => _ir(_comoFunciona)),
                EnlaceNav('Seguridad', () => _ir(_seguridad)),
                EnlaceNav('Para maestros', () => _ir(_maestros)),
                EnlaceNav('Directorio', () => context.go('/directorio')),
              ],
              acciones: [
                if (sesion.autenticado)
                  TextButton(
                    onPressed: () => context.go('/cuenta'),
                    child: const Text('Mi cuenta'),
                  )
                else
                  TextButton(
                    onPressed: () => context.go('/entrar'),
                    child: const Text('Entrar'),
                  ),
                BotonDescarga(
                  estilo: compacto
                      ? EstiloBotonDescarga.icono
                      : EstiloBotonDescarga.contorno,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const HeroLanding(),
                  const QueOfrecemos(),
                  KeyedSubtree(key: _comoFunciona, child: const ComoFunciona()),
                  KeyedSubtree(key: _seguridad, child: const Confianza()),
                  KeyedSubtree(key: _maestros, child: const ParaMaestros()),
                  const PieWeb(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
