import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/error/result.dart';
import '../../../core/security/boveda_sesion.dart';
import '../../../core/security/servicio_biometrico.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/avisos.dart';

/// Candado de la app nativa ligado a la [BovedaSesion].
///
/// * **Al abrir:** si la sesión guardada expiró, la bóveda la retiene; solo
///   tras la huella se libera y se renueva con [onSesionLiberada].
/// * **Al volver de segundo plano** tras [inactividadMaxima]: se vuelve a
///   cerrar la bóveda y a pedir la huella.
/// * Sin sesión guardada no hay nada que proteger: pasa directo al login.
class CandadoBiometrico extends StatefulWidget {
  /// Crea el candado.
  const CandadoBiometrico({
    super.key,
    required this.servicio,
    required this.boveda,
    required this.onSesionLiberada,
    required this.child,
    this.inactividadMaxima = const Duration(minutes: 5),
  });

  /// Servicio de autenticación local.
  final ServicioBiometrico servicio;

  /// Bóveda que custodia los tokens.
  final BovedaSesion boveda;

  /// Restaura la sesión en Supabase (normalmente `auth.recoverSession`).
  final Future<void> Function(String sesionJson) onSesionLiberada;

  /// Contenido protegido.
  final Widget child;

  /// Tiempo en segundo plano tras el cual se vuelve a pedir.
  final Duration inactividadMaxima;

  @override
  State<CandadoBiometrico> createState() => _CandadoBiometricoState();
}

class _CandadoBiometricoState extends State<CandadoBiometrico>
    with WidgetsBindingObserver {
  late bool _bloqueado = widget.boveda.requiereBiometria;
  bool _verificando = false;
  DateTime? _enFondoDesde;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_bloqueado) unawaited(_desbloquear());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) _enFondoDesde = DateTime.now();
    if (s == AppLifecycleState.resumed &&
        widget.boveda.tieneSesion &&
        _enFondoDesde != null &&
        DateTime.now().difference(_enFondoDesde!) > widget.inactividadMaxima) {
      widget.boveda.bloquear();
      setState(() => _bloqueado = true);
      unawaited(_desbloquear());
    }
  }

  Future<void> _desbloquear() async {
    if (_verificando) return;
    setState(() => _verificando = true);
    // Sin biometría ni PIN en el equipo no se puede exigir: se libera y el
    // refresh token (cifrado) sigue siendo la barrera.
    final r = await widget.servicio.disponible()
        ? await widget.servicio.autenticar(
            motivo: 'Confirma que eres tú para abrir Talachas',
          )
        : const Ok<void>(null);
    if (!mounted) return;

    switch (r) {
      case Ok():
        final json = widget.boveda.desbloquear();
        try {
          if (json != null) await widget.onSesionLiberada(json);
        } on Object {
          // Refresh token revocado o caducado: se borra y va al login.
          await widget.boveda.removePersistedSession();
          if (mounted)
            Avisos.mostrar(
              context,
              'Tu sesión terminó. Vuelve a entrar con tu celular.',
            );
        }
        if (mounted) setState(() => _bloqueado = false);
      case Err(:final failure):
        Avisos.fallo(context, failure);
    }
    if (mounted) setState(() => _verificando = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_bloqueado) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.fingerprint_rounded,
                      size: 112,
                      color: context.colores.primario,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Talachas está protegido',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Usa tu huella o Face ID para continuar.',
                      style: TextStyle(color: context.colores.tintaSuave),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _verificando ? null : _desbloquear,
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text('Desbloquear'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
