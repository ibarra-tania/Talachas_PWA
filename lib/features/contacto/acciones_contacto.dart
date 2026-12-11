import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/di/injector.dart';
import '../../core/error/result.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/breakpoints.dart';
import '../../core/ui/avisos.dart';
import 'contacto_repository.dart';
import 'formulario_cotizacion.dart';

/// Llamadas a la acción del perfil público, sin crear cuenta:
/// "Contactar por WhatsApp" (si el maestro lo autorizó) y "Pedir cotización".
class AccionesContacto extends StatefulWidget {
  /// Crea las acciones.
  const AccionesContacto({
    super.key,
    required this.slug,
    required this.nombre,
    required this.aceptaWhatsapp,
  });

  /// Maestro.
  final String slug;

  /// Nombre del maestro (para los textos).
  final String nombre;

  /// El maestro dio permiso de contacto por WhatsApp.
  final bool aceptaWhatsapp;

  @override
  State<AccionesContacto> createState() => _AccionesContactoState();
}

class _AccionesContactoState extends State<AccionesContacto> {
  bool _abriendo = false;

  Future<void> _whatsapp() async {
    setState(() => _abriendo = true);
    final r = await sl<ContactoRepository>().enlaceWhatsApp(widget.slug);
    if (!mounted) return;
    setState(() => _abriendo = false);
    switch (r) {
      case Ok(:final value):
        await launchUrl(value, mode: LaunchMode.externalApplication);
      case Err(:final failure):
        Avisos.fallo(context, failure);
    }
  }

  Future<void> _cotizar() async {
    final enviado = await mostrarFormularioCotizacion(
      context,
      slug: widget.slug,
      nombreMaestro: widget.nombre,
    );
    if (enviado == true && mounted) {
      Avisos.mostrar(
        context,
        'Listo. ${widget.nombre} recibió tu solicitud y te contactará.',
        tipo: TipoAviso.exito,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cotizar = OutlinedButton.icon(
      onPressed: _cotizar,
      icon: const Icon(Icons.request_quote_rounded),
      label: const Text('Pedir cotización'),
    );
    if (!widget.aceptaWhatsapp) return cotizar;

    final whatsapp = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.whatsapp,
        foregroundColor: context.colores.tinta,
      ),
      onPressed: _abriendo ? null : () => unawaited(_whatsapp()),
      icon: _abriendo
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : const Icon(Icons.chat_rounded),
      label: const Text('Escribir por WhatsApp'),
    );
    // En pantallas medianas, lado a lado; en móvil, apiladas a todo el ancho.
    return context.claseTamano == ClaseTamano.media
        ? Row(
            children: [
              Expanded(child: whatsapp),
              const SizedBox(width: 8),
              Expanded(child: cotizar),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [whatsapp, const SizedBox(height: 8), cotizar],
          );
  }
}
