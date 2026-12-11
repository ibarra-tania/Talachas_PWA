import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/sesion_notifier.dart';
import '../../core/di/injector.dart';
import '../../core/error/result.dart';
import '../../core/security/accion_critica.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/avisos.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/markdown_simple.dart';
import '../../core/ui/skeleton.dart';
import 'privacidad_repository.dart';

/// Aviso de privacidad con consentimiento explícito y granular.
///
/// * El botón "Aceptar" se habilita solo tras desplazarse hasta el final.
/// * Cada finalidad opcional es un interruptor independiente que puede negarse.
/// * Sin aceptar, el router no deja avanzar (y la BD rechaza los datos).
class ConsentimientoPage extends StatefulWidget {
  /// Crea la página.
  const ConsentimientoPage({super.key});

  @override
  State<ConsentimientoPage> createState() => _ConsentimientoPageState();
}

class _ConsentimientoPageState extends State<ConsentimientoPage> {
  final _repo = sl<PrivacidadRepository>();
  final _scroll = ScrollController();
  AvisoPrivacidad? _aviso;
  String? _error;
  bool _leido = false;
  bool _enviando = false;
  bool _fotos = true, _colonia = true, _empresas = false, _whatsapp = false;

  /// `true` si el usuario ya tenía una decisión registrada: vino a revisar o
  /// cambiar permisos, no a aceptar por primera vez.
  bool _yaDecidio = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_leido && _scroll.position.extentAfter < 24)
        setState(() => _leido = true);
    });
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final (r, actual) = await (
      _repo.avisoVigente(),
      _repo.consentimientoActual(),
    ).wait;
    if (!mounted) return;
    setState(() {
      switch (r) {
        case Ok(:final value):
          _aviso = value;
        case Err(:final failure):
          _error = failure.mensaje;
      }
      // Partir de lo que el usuario ya eligió (no de valores por defecto).
      if (actual case Ok(value: final c?)) {
        _fotos = c.publicarFotos;
        _colonia = c.mostrarColonia;
        _empresas = c.contactoEmpresas;
        _whatsapp = c.contactoWhatsapp;
        _yaDecidio = true;
        // Si el aviso vigente no cambió, ya lo leyó antes.
        _leido = !sl<SesionNotifier>().requiereConsentimiento;
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _aceptar() async {
    if (_enviando) return; // evita registrar dos veces con un doble toque
    // Cambiar permisos ya otorgados es una acción crítica en la app nativa.
    if (_yaDecidio &&
        !kIsWeb &&
        !await AccionCritica.confirmar(
          context,
          motivo: 'Confirma que eres tú para cambiar tus permisos',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _enviando = true);
    final r = await _repo.registrar(
      _aviso!,
      Consentimiento(
        publicarFotos: _fotos,
        mostrarColonia: _colonia,
        contactoEmpresas: _empresas,
        contactoWhatsapp: _whatsapp,
      ),
    );
    if (!mounted) return;
    setState(() => _enviando = false);
    if (r case Err(:final failure)) {
      Avisos.fallo(context, failure);
      return;
    }
    await Haptics.exito();
    final sesion = sl<SesionNotifier>();
    final eraObligatorio = sesion.requiereConsentimiento;
    await sesion.refrescarConsentimiento(); // si era obligatorio, el router redirige solo
    if (!mounted || eraObligatorio) return;
    // Vino desde Perfil a cambiar permisos: confirmar y regresar.
    Avisos.mostrar(context, 'Permisos actualizados', tipo: TipoAviso.exito);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/perfil');
    }
  }

  @override
  Widget build(BuildContext context) {
    final aviso = _aviso;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _yaDecidio ? 'Privacidad y permisos' : 'Aviso de privacidad',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: _error != null
              ? Center(child: Text(_error!))
              : aviso == null
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Skeleton(height: 300),
                )
              : Column(
                  children: [
                    Expanded(
                      child: Scrollbar(
                        controller: _scroll,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Versión ${aviso.version}',
                                style: TextStyle(
                                  color: context.colores.tintaSuave,
                                ),
                              ),
                              const SizedBox(height: 12),
                              MarkdownSimple(aviso.contenido),
                              const SizedBox(height: 24),
                              Text(
                                'Tú decides',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              SwitchListTile(
                                value: _fotos,
                                onChanged: (v) => setState(() => _fotos = v),
                                title: const Text(
                                  'Publicar fotos de mis trabajos',
                                ),
                                subtitle: const Text(
                                  'Si lo apagas, tus fotos dejan de verse de inmediato.',
                                ),
                              ),
                              SwitchListTile(
                                value: _colonia,
                                onChanged: (v) => setState(() => _colonia = v),
                                title: const Text('Mostrar mi colonia'),
                                subtitle: const Text(
                                  'Nunca mostramos tu domicilio ni tu ubicación exacta.',
                                ),
                              ),
                              SwitchListTile(
                                value: _empresas,
                                onChanged: (v) => setState(() => _empresas = v),
                                title: const Text(
                                  'Recibir contacto de empresas',
                                ),
                              ),
                              SwitchListTile(
                                value: _whatsapp,
                                onChanged: (v) => setState(() => _whatsapp = v),
                                title: const Text(
                                  'Recibir mensajes de clientes por WhatsApp',
                                ),
                                subtitle: const Text(
                                  'Muestra el botón "Contactar por WhatsApp" en tu perfil. Tu número no aparece en la '
                                  'página; el cliente lo verá en WhatsApp solo al escribirte.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _leido && !_enviando ? _aceptar : null,
                            child: Text(
                              !_leido
                                  ? 'Lee hasta el final para aceptar'
                                  : _yaDecidio
                                  ? 'Guardar mis permisos'
                                  : 'Acepto el aviso',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
