import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/auth_repository.dart';
import '../../domain/validadores.dart';
import 'componentes_acceso.dart';

/// Registro en la web (`/registro[?rol=trabajador]`).
///
/// Si el proyecto no exige confirmar el correo, la sesión empieza al momento
/// y se pasa a `/bienvenida` (el router intercala el aviso de privacidad).
/// Si lo exige, se explica qué hacer con el enlace.
class RegistroPage extends StatefulWidget {
  /// Crea la página.
  const RegistroPage({super.key, this.rolInicial = RolCuenta.cliente});

  /// Rol preseleccionado (desde "Crear cuenta" de la banda de maestros).
  final RolCuenta rolInicial;

  @override
  State<RegistroPage> createState() => _RegistroPageState();
}

class _RegistroPageState extends State<RegistroPage> {
  final _auth = sl<AuthRepository>();
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  late RolCuenta _rol = widget.rolInicial;
  bool _cargando = false;
  String? _error;
  String? _correoPorConfirmar;

  @override
  void dispose() {
    for (final c in [_nombre, _correo, _contrasena]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _crear() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _cargando = true);
    final r = await _auth.registrar(
      correo: _correo.text,
      contrasena: _contrasena.text,
      nombre: _nombre.text,
      rol: _rol,
      redireccion: Uri.base.resolve('/bienvenida'),
    );
    if (!mounted) return;
    setState(() => _cargando = false);
    switch (r) {
      case Ok(value: ResultadoRegistro.sesionIniciada):
        TextInput.finishAutofillContext();
        context.go('/bienvenida');
      case Ok(value: ResultadoRegistro.confirmarCorreo):
        TextInput.finishAutofillContext();
        setState(() => _correoPorConfirmar = _correo.text.trim());
      case Err(:final failure):
        await HapticFeedback.mediumImpact();
        setState(() => _error = failure.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_correoPorConfirmar != null)
      return _RevisaTuCorreo(correo: _correoPorConfirmar!);
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return MarcoAcceso(
      titulo: 'Crea tu cuenta',
      pie: const EnlaceAcceso(
        prefijo: '¿Ya tienes cuenta?',
        texto: 'Entrar',
        ruta: '/entrar',
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectorRol(
              valor: _rol,
              alCambiar: (r) => setState(() => _rol = r),
            ),
            const SizedBox(height: Espacio.s3),
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              autovalidateMode: AutovalidateMode.onUnfocus,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: _rol == RolCuenta.trabajador
                    ? 'Tu nombre o el de tu negocio'
                    : 'Tu nombre',
                helperText: _rol == RolCuenta.trabajador
                    ? 'Así te verán tus clientes.'
                    : null,
                counterText: '',
              ),
              validator: validarNombre,
            ),
            const SizedBox(height: Espacio.s2),
            CampoCorreo(controlador: _correo),
            const SizedBox(height: Espacio.s2),
            CampoContrasena(
              controlador: _contrasena,
              nueva: true,
              etiqueta: 'Crea una contraseña',
              alEnviar: _crear,
            ),
            const SizedBox(height: Espacio.s3),
            Text(
              'Antes de usar tu cuenta revisarás el aviso de privacidad y decidirás qué se publica.',
              style: t.bodySmall?.copyWith(color: c.tintaSuave),
            ),
            const SizedBox(height: Espacio.s2),
            ErrorFormulario(_error),
            BotonEnviar(
              texto: 'Crear cuenta',
              cargando: _cargando,
              alTocar: _crear,
            ),
          ],
        ),
      ),
    );
  }
}

class _RevisaTuCorreo extends StatelessWidget {
  const _RevisaTuCorreo({required this.correo});

  final String correo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return MarcoAcceso(
      titulo: 'Revisa tu correo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.mark_email_unread_outlined, size: 40, color: c.tinta),
          const SizedBox(height: Espacio.s2),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Te enviamos un enlace a '),
                TextSpan(
                  text: correo,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const TextSpan(
                  text: '. Ábrelo en este dispositivo para activar tu cuenta.',
                ),
              ],
            ),
            style: t.bodyLarge,
          ),
          const SizedBox(height: Espacio.s2),
          Text(
            'Si no llega en unos minutos, busca en la carpeta de spam o de promociones.',
            style: t.bodyMedium?.copyWith(color: c.tintaSuave),
          ),
          const SizedBox(height: Espacio.s4),
          OutlinedButton(
            onPressed: () => context.go('/entrar'),
            child: const Text('Ir a entrar'),
          ),
        ],
      ),
    );
  }
}
