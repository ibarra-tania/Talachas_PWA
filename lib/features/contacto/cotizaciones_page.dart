import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/di/injector.dart';
import '../../core/error/mapeo_errores.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/avisos.dart';
import '../../core/ui/componentes.dart';
import '../../core/ui/skeleton.dart';

/// Solicitud de cotización recibida (vista del maestro).
class Cotizacion {
  /// Crea la cotización.
  const Cotizacion({
    required this.id,
    required this.nombre,
    required this.contacto,
    required this.descripcion,
    required this.estado,
    required this.fecha,
    this.colonia,
  });

  /// Deserializa una fila de `cotizaciones`.
  factory Cotizacion.fromJson(Map<String, dynamic> j) => Cotizacion(
    id: j['id'] as String,
    nombre: j['nombre_cliente'] as String,
    contacto: j['contacto_cliente'] as String,
    descripcion: j['descripcion'] as String,
    colonia: j['colonia'] as String?,
    estado: j['estado'] as String,
    fecha: DateTime.parse(j['created_at'] as String),
  );

  /// Id.
  final String id;

  /// Nombre del cliente.
  final String nombre;

  /// Teléfono o correo.
  final String contacto;

  /// Qué necesita.
  final String descripcion;

  /// Colonia.
  final String? colonia;

  /// nueva | vista | respondida | descartada.
  final String estado;

  /// Fecha de envío.
  final DateTime fecha;

  /// `true` si el contacto es un correo.
  bool get esCorreo => contacto.contains('@');
}

/// Bandeja de solicitudes de cotización del maestro (RLS: solo las suyas).
class CotizacionesPage extends StatefulWidget {
  /// Crea la página.
  const CotizacionesPage({super.key});

  @override
  State<CotizacionesPage> createState() => _CotizacionesPageState();
}

class _CotizacionesPageState extends State<CotizacionesPage> {
  final _client = sl<SupabaseClient>();
  late Future<List<Cotizacion>> _datos = _cargar();

  Future<List<Cotizacion>> _cargar() async {
    final filas = await _client
        .from('cotizaciones')
        .select('id, nombre_cliente, contacto_cliente, descripcion, colonia, estado, created_at')
        .neq('estado', 'descartada')
        .order('created_at', ascending: false)
        .limit(100);
    return [for (final f in filas) Cotizacion.fromJson(f)];
  }

  Future<void> _marcar(Cotizacion c, String estado) async {
    try {
      await _client.from('cotizaciones').update({'estado': estado}).eq('id', c.id);
      if (mounted) setState(() => _datos = _cargar());
    } on Object catch (e) {
      if (mounted) Avisos.fallo(context, mapearError(e));
    }
  }

  Future<void> _responder(Cotizacion c) async {
    final digitos = c.contacto.replaceAll(RegExp(r'\D'), '');
    final saludo = Uri.encodeComponent('Hola ${c.nombre}, soy tu maestro de Talachas. Vi tu solicitud: ');
    final uri = c.esCorreo
        ? Uri(scheme: 'mailto', path: c.contacto, query: 'subject=Cotización Talachas')
        : Uri.parse('https://wa.me/${digitos.length == 10 ? '52$digitos' : digitos}?text=$saludo');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    await _marcar(c, 'respondida');
  }

  @override
  Widget build(BuildContext context) {
    final fecha = DateFormat.MMMd('es_MX').add_Hm();
    return Scaffold(
      appBar: AppBar(title: const Text('Solicitudes de clientes')),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _datos = _cargar()),
        child: FutureBuilder<List<Cotizacion>>(
          future: _datos,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return ListView(padding: const EdgeInsets.all(16), children: const [Skeleton(height: 120)]);
            }
            final lista = snap.data ?? const [];
            if (snap.hasError || lista.isEmpty) {
              final mensajeError = snap.hasError ? mapearError(snap.error!).mensaje : null;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AvisoInfo(
                    color: snap.hasError ? context.colores.peligro : null,
                    icono: snap.hasError ? Icons.cloud_off_rounded : Icons.info_outline_rounded,
                    texto:
                        mensajeError ??
                        'Aún no tienes solicitudes. Comparte tu perfil: los clientes pueden pedirte cotización sin crear cuenta.',
                  ),
                  if (snap.hasError) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _datos = _cargar()),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reintentar'),
                      ),
                    ),
                  ],
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final c = lista[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(c.nombre, style: const TextStyle(fontWeight: FontWeight.w800)),
                            ),
                            if (c.estado == 'nueva')
                              PastillaEstado(
                                texto: 'Nueva',
                                color: context.colores.alerta,
                                icono: Icons.fiber_new_rounded,
                                compacta: true,
                              ),
                          ],
                        ),
                        Text(
                          [fecha.format(c.fecha.toLocal()), c.colonia].whereType<String>().join(', '),
                          style: TextStyle(color: context.colores.tintaSuave, fontSize: 12.5),
                        ),
                        const SizedBox(height: 8),
                        Text(c.descripcion, style: const TextStyle(height: 1.4)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => unawaited(_responder(c)),
                                icon: Icon(c.esCorreo ? Icons.mail_rounded : Icons.chat_rounded),
                                label: const Text('Responder'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Descartar',
                              onPressed: () => unawaited(_marcar(c, 'descartada')),
                              icon: Icon(Icons.archive_outlined, color: context.colores.tintaSuave),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
