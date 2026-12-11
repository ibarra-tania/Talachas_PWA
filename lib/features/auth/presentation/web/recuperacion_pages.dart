import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/avisos.dart';
import '../../domain/auth_repository.dart';
import 'componentes_acceso.dart';

/// `/recuperar`: pide el correo y envía el enlace para crear otra contraseña.
class RecuperarPage extends StatefulWidget {
  /// Crea la página.
  const RecuperarPage({super.key});

  @override
  State<RecuperarPage> createState() => _RecuperarPageState();
}

class _RecuperarPageState extends State<RecuperarPage> {
  final _auth = sl<AuthRepository>();
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  bool _cargando = false;
  bool _enviado = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _cargando = true);
    final r = await _auth.enviarRecuperacion(
      correo: _correo.text,
      redireccion: Uri.base.resolve('/nueva-contrasena'),
    );
    if (!mounted) return;
    setState(() {
      _cargando = false;
      if (r case Err(:final failure)) {
        _error = failure.mensaje;
      } else {
        _enviado = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    if (_enviado) {
      return MarcoAcceso(
        titulo: 'Revisa tu correo',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Si '),
                  TextSpan(
                    text: _correo.text.trim(),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const TextSpan(
                    text: ' tiene cuenta, le llegará un enlace para crear una contraseña nueva. Vence en una hora.',
                  ),
                ],
              ),
              style: t.bodyLarge,
            ),
            const SizedBox(height: Espacio.s4),
            OutlinedButton(
              onPressed: () => context.go('/entrar'),
              child: const Text('Volver a entrar'),
            ),
          ],
        ),
      );
    }
    return MarcoAcceso(
      titulo: 'Recupera tu acceso',
      bajada: 'Escribe el correo de tu cuenta y te mandamos un enlace para crear otra contraseña.',
      pie: const EnlaceAcceso(
        prefijo: '¿Te acordaste?',
        texto: 'Volver a entrar',
        ruta: '/entrar',
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoCorreo(
              controlador: _correo,
              autofocus: true,
              alEnviar: _enviar,
            ),
            const SizedBox(height: Espacio.s3),
            ErrorFormulario(_error),
            BotonEnviar(
              texto: 'Enviar enlace',
              cargando: _cargando,
              alTocar: _enviar,
            ),
            const SizedBox(height: Espacio.s2),
            Text(
              '¿Entraste con tu celular? No necesitas contraseña: usa "Con celular" en Entrar.',
              style: t.bodySmall?.copyWith(color: c.tintaSuave),
            ),
          ],
        ),
      ),
    );
  }
}

/// `/nueva-contrasena`: destino del enlace de recuperación. Supabase abre la
/// sesión con el código del enlace (PKCE) antes de pintar esta pantalla.
class NuevaContrasenaPage extends StatefulWidget {
  /// Crea la página.
  const NuevaContrasenaPage({super.key});

  @override
  State<NuevaContrasenaPage> createState() => _NuevaContrasenaPageState();
}

class _NuevaContrasenaPageState extends State<NuevaContrasenaPage> {
  final _auth = sl<AuthRepository>();
  final _form = GlobalKey<FormState>();
  final _nueva = TextEditingController();
  final _repetida = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _nueva.dispose();
    _repetida.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _cargando = true);
    final r = await _auth.cambiarContrasena(_nueva.text);
    if (!mounted) return;
    setState(() => _cargando = false);
    switch (r) {
      case Ok():
        Avisos.mostrar(
          context,
          'Contraseña actualizada',
          tipo: TipoAviso.exito,
        );
        context.go('/cuenta');
      case Err(:final failure):
        setState(() => _error = failure.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_auth.autenticado) {
      return MarcoAcceso(
        titulo: 'El enlace ya no sirve',
        bajada: 'Venció o ya se usó. Pide otro: llega en un minuto.',
        child: FilledButton(
          onPressed: () => context.go('/recuperar'),
          child: const Text('Pedir otro enlace'),
        ),
      );
    }
    return MarcoAcceso(
      titulo: 'Crea una contraseña nueva',
      bajada: _auth.correo == null ? null : 'Para ${_auth.correo}.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoContrasena(
              controlador: _nueva,
              nueva: true,
              etiqueta: 'Contraseña nueva',
            ),
            const SizedBox(height: Espacio.s2),
            CampoContrasena(
              controlador: _repetida,
              etiqueta: 'Escríbela otra vez',
              alEnviar: _guardar,
              validador: (v) =>
                  v != _nueva.text ? 'No coincide con la anterior.' : null,
            ),
            const SizedBox(height: Espacio.s3),
            ErrorFormulario(_error),
            BotonEnviar(
              texto: 'Guardar contraseña',
              cargando: _cargando,
              alTocar: _guardar,
            ),
          ],
        ),
      ),
    );
  }
}
