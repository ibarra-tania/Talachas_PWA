import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/env.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/error/result.dart';
import '../../../../core/platform/puente_web.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/preferencia_tema.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/avisos.dart';
import '../../../auth/domain/auth_repository.dart';
import '../../../auth/presentation/web/componentes_acceso.dart';
import '../../../perfil/data/mi_perfil_repository.dart';
import '../../data/cuenta_repository.dart';

/// Ajustes de la cuenta: acceso, apariencia, privacidad, sesión y borrado.
class SeccionAjustes extends StatelessWidget {
  /// Crea la sección.
  const SeccionAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = sl<AuthRepository>();
    final tema = sl<PreferenciaTema>();
    final c = context.colores;
    final correo = auth.correo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grupo(
          titulo: 'Acceso',
          filas: [
            _Fila(
              titulo: correo == null ? 'Entras con tu celular' : 'Correo',
              detalle: correo ?? 'Recibes un código por SMS cada vez que entras. No necesitas contraseña.',
            ),
            if (correo != null)
              _Fila(
                titulo: 'Contraseña',
                detalle: 'Cámbiala si crees que alguien más la conoce.',
                accion: OutlinedButton(onPressed: () => _cambiarContrasena(context), child: const Text('Cambiar')),
              ),
          ],
        ),
        _Grupo(
          titulo: 'Apariencia',
          filas: [
            ValueListenableBuilder<ThemeMode>(
              valueListenable: tema,
              builder: (context, modo, _) => RadioGroup<ThemeMode>(
                groupValue: modo,
                onChanged: (m) => tema.cambiar(m!),
                child: const Column(
                  children: [
                    RadioListTile(
                      value: ThemeMode.system,
                      title: Text('Como el sistema'),
                      subtitle: Text('Cambia sola entre claro y oscuro.'),
                    ),
                    RadioListTile(
                      value: ThemeMode.light,
                      title: Text('Claro'),
                      subtitle: Text('Se lee mejor a pleno sol.'),
                    ),
                    RadioListTile(value: ThemeMode.dark, title: Text('Oscuro')),
                  ],
                ),
              ),
            ),
          ],
        ),
        _Grupo(
          titulo: 'Privacidad',
          filas: [
            _Fila(
              titulo: 'Qué se publica',
              detalle: 'Fotos de tus trabajos, tu colonia, el botón de WhatsApp y el contacto de empresas.',
              accion: OutlinedButton(onPressed: () => context.push('/privacidad'), child: const Text('Revisar')),
            ),
            _Fila(
              titulo: 'Aviso de privacidad',
              detalle: 'Qué datos guardamos, para qué y cómo ejercer tus derechos ARCO.',
              accion: TextButton(onPressed: () => context.push('/aviso'), child: const Text('Leer')),
            ),
          ],
        ),
        if (kIsWeb) const _NotificacionesWeb(),
        _Grupo(
          titulo: 'Sesión',
          filas: [
            _Fila(
              titulo: 'Cerrar sesión',
              detalle: 'Tus datos se quedan guardados en tu cuenta.',
              accion: OutlinedButton(onPressed: () => _cerrarSesion(context), child: const Text('Cerrar sesión')),
            ),
          ],
        ),
        _Grupo(
          titulo: 'Eliminar cuenta',
          peligro: true,
          filas: [
            _Fila(
              titulo: 'Borrar todo',
              detalle: 'Se borran tu perfil, trabajos, fotos, reseñas y direcciones. No se puede deshacer.',
              accion: OutlinedButton(
                onPressed: () => _eliminar(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.peligro,
                  side: BorderSide(color: c.peligro),
                ),
                child: const Text('Eliminar cuenta'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _cerrarSesion(BuildContext context) async {
    // Primero a la portada: si no, el router manda a "Entrar" al perder la sesión.
    context.go('/');
    await sl<MiPerfilRepository>().limpiar();
    await sl<AuthRepository>().cerrarSesion();
  }

  Future<void> _cambiarContrasena(BuildContext context) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => const _DialogoContrasena());
    if (ok == true && context.mounted) Avisos.mostrar(context, 'Contraseña actualizada', tipo: TipoAviso.exito);
  }

  Future<void> _eliminar(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Eliminar cuenta'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Se borran tu perfil, tus trabajos, fotos, reseñas y direcciones. No se puede deshacer.'),
                const SizedBox(height: Espacio.s2),
                const Text('Escribe ELIMINAR para confirmar.'),
                const SizedBox(height: Espacio.s1),
                TextField(controller: ctrl, autofocus: true, onChanged: (_) => set(() {})),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: context.colores.peligro,
                foregroundColor: context.colores.sobrePrimario,
              ),
              onPressed: ctrl.text.trim().toUpperCase() == 'ELIMINAR' ? () => Navigator.pop(c, true) : null,
              child: const Text('Eliminar cuenta'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (ok != true || !context.mounted) return;
    final r = await sl<AuthRepository>().eliminarCuenta();
    if (!context.mounted) return;
    switch (r) {
      case Ok():
        await sl<MiPerfilRepository>().limpiar();
        if (!context.mounted) return;
        Avisos.mostrar(context, 'Tu cuenta se eliminó');
        context.go('/');
      case Err(:final failure):
        Avisos.fallo(context, failure);
    }
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({required this.titulo, required this.filas, this.peligro = false});

  final String titulo;
  final List<Widget> filas;
  final bool peligro;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espacio.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: t.titleMedium?.copyWith(color: peligro ? c.peligro : null)),
          const SizedBox(height: Espacio.s1),
          Container(
            decoration: BoxDecoration(
              color: c.superficie,
              borderRadius: BorderRadius.circular(Radios.ficha),
              border: Border.all(color: peligro ? c.peligro.withValues(alpha: 0.5) : c.borde),
            ),
            child: Column(
              children: [
                for (final (i, f) in filas.indexed) ...[if (i > 0) const Divider(), f],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.titulo, required this.detalle, this.accion});

  final String titulo;
  final String detalle;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(Espacio.s2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: t.titleSmall),
                const SizedBox(height: Espacio.s05),
                Text(detalle, style: t.bodySmall),
              ],
            ),
          ),
          if (accion != null) ...[const SizedBox(width: Espacio.s2), accion!],
        ],
      ),
    );
  }
}

class _DialogoContrasena extends StatefulWidget {
  const _DialogoContrasena();

  @override
  State<_DialogoContrasena> createState() => _DialogoContrasenaState();
}

class _DialogoContrasenaState extends State<_DialogoContrasena> {
  final _form = GlobalKey<FormState>();
  final _nueva = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _nueva.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    final r = await sl<AuthRepository>().cambiarContrasena(_nueva.text);
    if (!mounted) return;
    switch (r) {
      case Ok():
        Navigator.pop(context, true);
      case Err(:final failure):
        setState(() {
          _cargando = false;
          _error = failure.mensaje;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cambiar contraseña'),
    content: SizedBox(
      width: 400,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoContrasena(controlador: _nueva, nueva: true, etiqueta: 'Contraseña nueva', alEnviar: _guardar),
            const SizedBox(height: Espacio.s2),
            ErrorFormulario(_error),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
      FilledButton(onPressed: _cargando ? null : _guardar, child: Text(_cargando ? 'Guardando…' : 'Guardar')),
    ],
  );
}

class _NotificacionesWeb extends StatefulWidget {
  const _NotificacionesWeb();

  @override
  State<_NotificacionesWeb> createState() => _NotificacionesWebState();
}

class _NotificacionesWebState extends State<_NotificacionesWeb> {
  final _puente = sl<PuenteWeb>();
  bool _ocupado = false;

  Future<void> _activar() async {
    if (Env.vapidPublicKey.isEmpty) {
      Avisos.mostrar(context, 'Falta configurar VAPID_PUBLIC_KEY para activar alertas push.');
      return;
    }
    setState(() => _ocupado = true);
    final datos = await _puente.suscribirPush(Env.vapidPublicKey);
    if (!mounted) return;
    if (datos == null) {
      setState(() => _ocupado = false);
      final bloqueado = _puente.estadoPermisoPush == EstadoPermisoPush.denegado;
      Avisos.mostrar(
        context,
        bloqueado
            ? 'Permiso bloqueado en el navegador. Habilita las notificaciones desde el candado de la barra.'
            : 'No se activaron las notificaciones.',
      );
      return;
    }
    final r = await sl<CuentaRepository>().guardarSuscripcionPush(
      endpoint: datos['endpoint']!,
      p256dh: datos['p256dh']!,
      auth: datos['auth']!,
    );
    if (!mounted) return;
    setState(() => _ocupado = false);
    switch (r) {
      case Ok():
        Avisos.mostrar(context, 'Alertas Web Push activadas en este navegador.', tipo: TipoAviso.exito);
      case Err(:final failure):
        Avisos.fallo(context, failure);
    }
  }

  Future<void> _desactivar() async {
    setState(() => _ocupado = true);
    final endpoint = await _puente.desuscribirPush();
    if (endpoint != null) {
      await sl<CuentaRepository>().eliminarSuscripcionPush(endpoint);
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    Avisos.mostrar(context, 'Alertas desactivadas en este navegador.');
  }

  @override
  Widget build(BuildContext context) {
    final estado = _puente.estadoPermisoPush;
    final sinLlave = Env.vapidPublicKey.isEmpty;
    final detalle = switch (estado) {
      EstadoPermisoPush.concedido =>
        'Activas en este navegador. Recibirás aviso cuando un cliente confirme tu trabajo.',
      EstadoPermisoPush.denegado =>
        'Bloqueadas en el navegador. Actívalas en los permisos del sitio para recibir avisos.',
      EstadoPermisoPush.pendiente =>
        sinLlave
            ? 'Configura VAPID_PUBLIC_KEY en el entorno para habilitar alertas en este navegador.'
            : 'Entérate al instante cuando un cliente confirme un servicio.',
      EstadoPermisoPush.noSoportado => 'Este navegador no soporta notificaciones Web Push.',
    };

    return _Grupo(
      titulo: 'Notificaciones',
      filas: [
        _Fila(
          titulo: 'Alertas en este navegador',
          detalle: detalle,
          accion: switch (estado) {
            EstadoPermisoPush.concedido => OutlinedButton(
              onPressed: _ocupado ? null : _desactivar,
              child: Text(_ocupado ? 'Actualizando…' : 'Desactivar'),
            ),
            EstadoPermisoPush.pendiente when !sinLlave => OutlinedButton(
              onPressed: _ocupado ? null : _activar,
              child: Text(_ocupado ? 'Activando…' : 'Activar alertas'),
            ),
            _ => null,
          },
        ),
      ],
    );
  }
}
