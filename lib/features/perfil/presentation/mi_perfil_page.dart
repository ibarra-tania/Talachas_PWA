import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/catalogos.dart';
import '../../../core/config/env.dart';
import '../../../core/di/injector.dart';
import '../../../core/error/result.dart';
import '../../../core/security/accion_critica.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/avisos.dart';
import '../../../core/ui/componentes.dart';
import '../../../core/ui/skeleton.dart';
import '../../auth/domain/auth_repository.dart';
import '../../trabajos/domain/entities/trabajo.dart';
import '../../trabajos/domain/repositories/trabajo_repository.dart';
import '../../trabajos/presentation/pages/mis_trabajos_page.dart';
import '../data/mi_perfil_repository.dart';
import '../domain/mi_perfil.dart';

/// Panel "Perfil": quién soy, mi enlace público, privacidad y cuenta.
class MiPerfilPage extends StatefulWidget {
  /// Crea la página.
  const MiPerfilPage({super.key});

  @override
  State<MiPerfilPage> createState() => _MiPerfilPageState();
}

class _MiPerfilPageState extends State<MiPerfilPage> {
  final _repo = sl<MiPerfilRepository>();
  late final Stream<List<Trabajo>> _trabajos = sl<TrabajoRepository>()
      .observarMisTrabajos();

  @override
  void initState() {
    super.initState();
    unawaited(_repo.refrescar());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: RefreshIndicator(
        onRefresh: _repo.refrescar,
        child: ValueListenableBuilder<MiPerfil?>(
          valueListenable: _repo.actual,
          builder: (context, p, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (p == null) const Skeleton(height: 140) else _Cabecera(p),
              const SizedBox(height: 16),
              StreamBuilder<List<Trabajo>>(
                stream: _trabajos,
                builder: (_, s) {
                  final t = s.data ?? const <Trabajo>[];
                  return Row(
                    children: [
                      Expanded(
                        child: TarjetaMetrica(
                          valor: t.length,
                          etiqueta: 'Registrados',
                          icono: Icons.construction_rounded,
                          color: context.colores.primario,
                          onTap: () => context.go('/trabajos'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TarjetaMetrica(
                          valor: t
                              .where(FiltroTrabajos.verificados.incluye)
                              .length,
                          etiqueta: 'Verificados',
                          icono: Icons.verified_rounded,
                          color: context.colores.sello,
                          onTap: () => context.go('/trabajos?f=verificados'),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (p != null) ...[
                const SizedBox(height: 20),
                const TituloSeccion('Tu enlace público'),
                _EnlacePublico(p),
              ],
              const SizedBox(height: 20),
              const TituloSeccion('Cuenta'),
              Card(
                child: Column(
                  children: [
                    _Opcion(
                      icono: Icons.edit_rounded,
                      titulo: 'Editar mi perfil',
                      detalle: 'Nombre, oficio, colonia y presentación',
                      onTap: () => context.push('/editar-perfil'),
                    ),
                    const Divider(height: 1),
                    _Opcion(
                      icono: Icons.request_quote_outlined,
                      titulo: 'Solicitudes de clientes',
                      detalle: 'Cotizaciones que te pidieron desde tu perfil',
                      onTap: () => context.push('/cotizaciones'),
                    ),
                    const Divider(height: 1),
                    _Opcion(
                      icono: Icons.privacy_tip_outlined,
                      titulo: 'Privacidad y permisos',
                      detalle: 'Qué se publica de ti y aviso de privacidad',
                      onTap: () => context.push('/privacidad'),
                    ),
                    const Divider(height: 1),
                    _Opcion(
                      icono: Icons.logout_rounded,
                      titulo: 'Cerrar sesión',
                      onTap: () => _cerrarSesion(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: _Opcion(
                  icono: Icons.delete_forever_rounded,
                  color: context.colores.peligro,
                  titulo: 'Eliminar mi cuenta',
                  detalle:
                      'Borra tu perfil, trabajos y fotos de forma definitiva',
                  onTap: () => _eliminarCuenta(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _cerrarSesion(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Los trabajos que aún no se suben se quedan guardados y se enviarán cuando vuelvas a entrar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.limpiar();
    await sl<AuthRepository>().cerrarSesion(); // el router lleva al login
  }

  Future<void> _eliminarCuenta(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Eliminar cuenta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Se borran tu perfil, tus trabajos, fotos y reseñas. No se puede deshacer.\n\n'
                'Escribe ELIMINAR para confirmar.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                onChanged: (_) => set(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: context.colores.peligro,
              ),
              onPressed: ctrl.text.trim().toUpperCase() == 'ELIMINAR'
                  ? () => Navigator.pop(c, true)
                  : null,
              child: const Text('Eliminar cuenta'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (ok != true || !context.mounted) return;
    // Acción irreversible: además de escribir ELIMINAR, se exige huella / Face ID.
    if (!await AccionCritica.confirmar(
      context,
      motivo: 'Confirma que eres tú para eliminar tu cuenta',
    ))
      return;
    final r = await sl<AuthRepository>().eliminarCuenta();
    if (!context.mounted) return;
    if (r case Err(:final failure)) {
      Avisos.fallo(context, failure);
    } else {
      await _repo.limpiar();
    }
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera(this.p);

  final MiPerfil p;

  @override
  Widget build(BuildContext context) {
    final lugar = [
      p.colonia,
      p.municipio,
    ].where((s) => (s ?? '').trim().isNotEmpty).join(', ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarIniciales(p.nombre, tamano: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.nombre,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.oficio == null ? 'Sin oficio' : oficios[p.oficio]!,
                        style: TextStyle(
                          color: p.oficio == null
                              ? context.colores.tintaSuave
                              : context.colores.primario,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (lugar.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 15,
                              color: context.colores.tintaSuave,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                lugar,
                                style: TextStyle(
                                  color: context.colores.tintaSuave,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if ((p.bio ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(p.bio!, style: const TextStyle(height: 1.4)),
            ],
            if (p.pendientes.isNotEmpty) ...[
              const SizedBox(height: 14),
              AvisoInfo(
                icono: Icons.tips_and_updates_outlined,
                color: context.colores.primario,
                titulo: 'Tu perfil está al ${(p.completitud * 100).round()} %',
                texto:
                    'Falta: ${p.pendientes.join(', ')}. Un perfil completo genera más confianza.',
              ),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => context.push('/editar-perfil'),
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Editar perfil'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnlacePublico extends StatelessWidget {
  const _EnlacePublico(this.p);

  final MiPerfil p;

  @override
  Widget build(BuildContext context) {
    final enlace = '${Env.publicBaseUrl}/m/${p.slug}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Compártelo por WhatsApp: tus clientes ven tus trabajos verificados y reseñas, '
              'nunca tu ubicación. Tu teléfono solo lo ve quien te escribe, y solo si activas '
              '"Recibir mensajes por WhatsApp" en Privacidad.',
              style: TextStyle(color: context.colores.tintaSuave, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.colores.fondo,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: context.colores.borde),
              ),
              child: SelectableText(
                enlace,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/m/${p.slug}'),
                    icon: const Icon(Icons.visibility_rounded),
                    label: const Text('VER'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: enlace));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enlace copiado')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copiar'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.whatsapp,
                foregroundColor: context.colores.tinta,
              ),
              onPressed: () => launchUrl(
                Uri.https('wa.me', '/', {
                  'text': 'Mira mis trabajos verificados en Talachas: $enlace',
                }),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Compartir por WhatsApp'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.icono,
    required this.titulo,
    required this.onTap,
    this.detalle,
    this.color,
  });

  final IconData icono;
  final String titulo;
  final String? detalle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Icon(icono, color: color ?? context.colores.primario),
    title: Text(
      titulo,
      style: TextStyle(fontWeight: FontWeight.w700, color: color),
    ),
    subtitle: detalle == null
        ? null
        : Text(detalle!, style: TextStyle(color: context.colores.tintaSuave)),
    trailing: Icon(
      Icons.chevron_right_rounded,
      color: context.colores.tintaSuave,
    ),
  );
}
