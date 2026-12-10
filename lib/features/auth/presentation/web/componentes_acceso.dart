import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/ui/sello.dart';
import '../../../../core/ui/web/estructura_web.dart';
import '../../domain/auth_repository.dart';
import '../../domain/validadores.dart';

/// Pantalla dividida de acceso: a la izquierda, lo que gana la persona al
/// entrar (contexto, no decoración); a la derecha, el formulario.
///
/// En móvil y tableta solo queda el formulario con la marca arriba.
class MarcoAcceso extends StatelessWidget {
  /// Crea el marco.
  const MarcoAcceso({
    super.key,
    required this.titulo,
    this.bajada,
    required this.child,
    this.pie,
  });

  /// Título del formulario.
  final String titulo;

  /// Línea bajo el título.
  final String? bajada;

  /// Formulario.
  final Widget child;

  /// Enlace al pie ("¿No tienes cuenta? …").
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final amplio = context.claseTamano == ClaseTamano.expandida;
    final ancho = MediaQuery.sizeOf(context).width;

    final formulario = Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: Espacio.margen(ancho),
          vertical: Espacio.s6,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!amplio) ...[
                  const Align(alignment: Alignment.centerLeft, child: Marca()),
                  const SizedBox(height: Espacio.s6),
                ],
                Semantics(
                  header: true,
                  child: Text(titulo, style: t.headlineLarge),
                ),
                if (bajada != null) ...[
                  const SizedBox(height: Espacio.s1),
                  Text(
                    bajada!,
                    style: t.bodyLarge?.copyWith(color: c.tintaSuave),
                  ),
                ],
                const SizedBox(height: Espacio.s4),
                child,
                if (pie != null) ...[
                  const SizedBox(height: Espacio.s4),
                  const Divider(),
                  const SizedBox(height: Espacio.s2),
                  pie!,
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (!amplio) return Scaffold(body: SafeArea(child: formulario));

    return Scaffold(
      body: Row(
        children: [
          const Expanded(flex: 5, child: _PanelContexto()),
          Expanded(flex: 7, child: formulario),
        ],
      ),
    );
  }
}

class _PanelContexto extends StatelessWidget {
  const _PanelContexto();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    const puntos = [
      (
        Icons.bookmark_border_rounded,
        'Guarda tus direcciones y pide cotizaciones sin volver a escribirlas.',
      ),
      (
        Icons.verified_outlined,
        'Si eres maestro, tu perfil público junta los trabajos que tus clientes confirmaron.',
      ),
      (
        Icons.lock_outline_rounded,
        'Tu teléfono y tus direcciones nunca se publican.',
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: c.fondoAlterno,
        border: Border(right: BorderSide(color: c.borde)),
      ),
      padding: const EdgeInsets.all(Espacio.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Marca(),
          const Spacer(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              'Cada trabajo confirmado se queda contigo.',
              style: t.displaySmall,
            ),
          ),
          const SizedBox(height: Espacio.s4),
          for (final (icono, texto) in puntos)
            Padding(
              padding: const EdgeInsets.only(bottom: Espacio.s2),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icono, size: 22, color: c.tinta),
                    const SizedBox(width: Espacio.s2),
                    Expanded(
                      child: Text(
                        texto,
                        style: t.bodyLarge?.copyWith(color: c.tintaSuave),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Spacer(),
          const Align(
            alignment: Alignment.bottomRight,
            child: Sello(
              tamano: 112,
              semilla: 'acceso',
              arriba: 'PASAPORTE DE OFICIOS',
              abajo: 'TALACHAS',
              etiquetaAccesible: 'Sello de Talachas',
            ),
          ),
        ],
      ),
    );
  }
}

/// Recuadro de error del formulario (región *live* para lectores de pantalla).
class ErrorFormulario extends StatelessWidget {
  /// Crea el recuadro.
  const ErrorFormulario(this.mensaje, {super.key});

  /// Mensaje (si es `null` no se pinta nada).
  final String? mensaje;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return AnimatedSize(
      duration: Duracion.media,
      alignment: Alignment.topCenter,
      child: mensaje == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: Espacio.s2),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(Espacio.s2),
                  decoration: BoxDecoration(
                    color: c.peligro.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(Radios.control),
                    border: Border.all(color: c.peligro.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: c.peligro,
                        size: 20,
                      ),
                      const SizedBox(width: Espacio.s1),
                      Expanded(
                        child: Text(mensaje!, style: TextStyle(color: c.tinta)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// Botón principal con estado de carga (mantiene el ancho al cargar).
class BotonEnviar extends StatelessWidget {
  /// Crea el botón.
  const BotonEnviar({
    super.key,
    required this.texto,
    required this.cargando,
    required this.alTocar,
  });

  /// Texto.
  final String texto;

  /// Muestra el indicador y desactiva.
  final bool cargando;

  /// Acción.
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: cargando ? null : alTocar,
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
    child: cargando
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: context.colores.tintaSuave,
            ),
          )
        : Text(texto),
  );
}

/// Campo de correo con autocompletado.
class CampoCorreo extends StatelessWidget {
  /// Crea el campo.
  const CampoCorreo({
    super.key,
    required this.controlador,
    this.alEnviar,
    this.autofocus = false,
  });

  /// Controlador.
  final TextEditingController controlador;

  /// Al pulsar "siguiente" en el teclado.
  final VoidCallback? alEnviar;

  /// Foco inicial.
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controlador,
    autofocus: autofocus,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    autocorrect: false,
    textInputAction: TextInputAction.next,
    autovalidateMode: AutovalidateMode.onUnfocus,
    decoration: const InputDecoration(labelText: 'Correo'),
    validator: validarCorreo,
    onFieldSubmitted: alEnviar == null ? null : (_) => alEnviar!(),
  );
}

/// Campo de contraseña con "mostrar". Si [nueva], enseña los requisitos y
/// los va marcando mientras se escribe.
class CampoContrasena extends StatefulWidget {
  /// Crea el campo.
  const CampoContrasena({
    super.key,
    required this.controlador,
    this.nueva = false,
    this.etiqueta = 'Contraseña',
    this.alEnviar,
    this.validador,
  });

  /// Controlador.
  final TextEditingController controlador;

  /// `true` al crear o cambiar la contraseña.
  final bool nueva;

  /// Etiqueta.
  final String etiqueta;

  /// Al pulsar "enviar" en el teclado.
  final VoidCallback? alEnviar;

  /// Validador propio (por omisión, según [nueva]).
  final FormFieldValidator<String>? validador;

  @override
  State<CampoContrasena> createState() => _CampoContrasenaState();
}

class _CampoContrasenaState extends State<CampoContrasena> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: widget.controlador,
          obscureText: !_visible,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: [
            widget.nueva ? AutofillHints.newPassword : AutofillHints.password,
          ],
          textInputAction: widget.alEnviar == null
              ? TextInputAction.next
              : TextInputAction.done,
          autovalidateMode: AutovalidateMode.onUnfocus,
          onChanged: widget.nueva ? (_) => setState(() {}) : null,
          onFieldSubmitted: widget.alEnviar == null
              ? null
              : (_) => widget.alEnviar!(),
          validator:
              widget.validador ??
              (widget.nueva
                  ? validarContrasenaNueva
                  : validarContrasenaExistente),
          decoration: InputDecoration(
            labelText: widget.etiqueta,
            suffixIcon: IconButton(
              tooltip: _visible ? 'Ocultar contraseña' : 'Mostrar contraseña',
              icon: Icon(
                _visible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _visible = !_visible),
            ),
          ),
        ),
        if (widget.nueva) ...[
          const SizedBox(height: Espacio.s1),
          Semantics(
            liveRegion: true,
            child: Wrap(
              spacing: Espacio.s2,
              runSpacing: Espacio.s05,
              children: [
                for (final r in RequisitoContrasena.values)
                  Builder(
                    builder: (_) {
                      final ok = r.cumple(widget.controlador.text);
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            ok
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: ok ? c.sello : c.tintaSuave,
                          ),
                          const SizedBox(width: Espacio.s05),
                          Text(
                            r.texto,
                            style: t.bodySmall?.copyWith(
                              color: ok ? c.tinta : c.tintaSuave,
                            ),
                            semanticsLabel:
                                '${r.texto}: ${ok ? 'cumplido' : 'pendiente'}',
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Elección de tipo de cuenta: dos fichas que se comportan como radio.
class SelectorRol extends StatelessWidget {
  /// Crea el selector.
  const SelectorRol({super.key, required this.valor, required this.alCambiar});

  /// Rol elegido.
  final RolCuenta valor;

  /// Al elegir.
  final ValueChanged<RolCuenta> alCambiar;

  @override
  Widget build(BuildContext context) {
    final opciones = const [
      (
        RolCuenta.cliente,
        Icons.manage_search_rounded,
        'Busco maestros',
        'Guarda direcciones y pide cotizaciones.',
      ),
      (
        RolCuenta.trabajador,
        Icons.handyman_outlined,
        'Soy maestro',
        'Ten un perfil con tus trabajos confirmados.',
      ),
    ];
    return Semantics(
      label: 'Tipo de cuenta',
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, (rol, icono, titulo, detalle))
              in opciones.indexed) ...[
            if (i > 0) const SizedBox(width: Espacio.s1),
            Expanded(
              child: _FichaRol(
                icono: icono,
                titulo: titulo,
                detalle: detalle,
                elegida: valor == rol,
                alTocar: () => alCambiar(rol),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FichaRol extends StatelessWidget {
  const _FichaRol({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.elegida,
    required this.alTocar,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: elegida,
      button: true,
      label: '$titulo. $detalle',
      child: ExcludeSemantics(
        child: Material(
          color: elegida ? c.superficie : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radios.ficha),
            side: BorderSide(
              color: elegida ? c.tinta : c.borde,
              width: elegida ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              alTocar();
            },
            borderRadius: BorderRadius.circular(Radios.ficha),
            child: Padding(
              padding: EdgeInsets.all(elegida ? Espacio.s2 - 1 : Espacio.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icono, color: c.tinta),
                      const Spacer(),
                      Icon(
                        elegida
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: elegida ? c.tinta : c.tintaSuave,
                      ),
                    ],
                  ),
                  const SizedBox(height: Espacio.s1),
                  Text(titulo, style: t.titleSmall),
                  const SizedBox(height: Espacio.s05),
                  Text(detalle, style: t.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Enlace en línea ("Crear cuenta", "¿Olvidaste tu contraseña?").
class EnlaceAcceso extends StatelessWidget {
  /// Crea el enlace.
  const EnlaceAcceso({
    super.key,
    required this.texto,
    required this.ruta,
    this.prefijo,
  });

  /// Texto del enlace.
  final String texto;

  /// Ruta destino.
  final String ruta;

  /// Texto previo sin enlace.
  final String? prefijo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (prefijo != null)
          Text(
            '$prefijo ',
            style: t.bodyMedium?.copyWith(color: context.colores.tintaSuave),
          ),
        TextButton(
          onPressed: () => context.go(ruta),
          // Enlace en línea: subrayado con el acento, para distinguirlo del texto.
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: Espacio.s05),
            minimumSize: const Size(0, 40),
            textStyle: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: context.colores.primario,
              decorationThickness: 2,
            ),
          ),
          child: Text(texto),
        ),
      ],
    );
  }
}
