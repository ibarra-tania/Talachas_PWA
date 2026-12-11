import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/injector.dart';
import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/breakpoints.dart';
import 'contacto_repository.dart';

/// Abre el formulario de cotización adaptado al dispositivo:
/// hoja inferior en móvil y diálogo centrado en tableta/escritorio.
/// Devuelve `true` si se envió.
Future<bool?> mostrarFormularioCotizacion(
  BuildContext context, {
  required String slug,
  required String nombreMaestro,
}) {
  final formulario = FormularioCotizacion(
    slug: slug,
    nombreMaestro: nombreMaestro,
  );
  if (context.claseTamano == ClaseTamano.compacta) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colores.superficieAlta,
      builder: (_) => formulario,
    );
  }
  return showDialog<bool>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: context.colores.superficieAlta,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: formulario,
      ),
    ),
  );
}

/// Formulario "Pedir cotización" para visitantes sin cuenta.
class FormularioCotizacion extends StatefulWidget {
  /// Crea el formulario.
  const FormularioCotizacion({
    super.key,
    required this.slug,
    required this.nombreMaestro,
  });

  /// Maestro destinatario.
  final String slug;

  /// Nombre del maestro.
  final String nombreMaestro;

  @override
  State<FormularioCotizacion> createState() => _FormularioCotizacionState();
}

class _FormularioCotizacionState extends State<FormularioCotizacion> {
  final _nombre = TextEditingController();
  final _contacto = TextEditingController();
  final _colonia = TextEditingController();
  final _descripcion = TextEditingController();
  final _trampa = TextEditingController();
  bool _aviso = false;
  bool _enviando = false;
  ValidationFailure? _invalido;
  String? _error;

  @override
  void dispose() {
    for (final c in [_nombre, _contacto, _colonia, _descripcion, _trampa]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _errorDe(String codigo) =>
      _invalido?.codigo == codigo ? _invalido!.mensaje : null;

  Future<void> _enviar() async {
    final s = SolicitudCotizacion(
      slug: widget.slug,
      nombre: _nombre.text,
      contacto: _contacto.text,
      colonia: _colonia.text,
      descripcion: _descripcion.text,
      aceptaAviso: _aviso,
      trampa: _trampa.text,
    );
    setState(() {
      _invalido = s.validar();
      _error = null;
    });
    if (_invalido != null) return;

    setState(() => _enviando = true);
    final r = await sl<ContactoRepository>().solicitarCotizacion(s);
    if (!mounted) return;
    setState(() => _enviando = false);
    switch (r) {
      case Ok():
        Navigator.of(context).pop(true);
      case Err(:final failure):
        setState(() => _error = failure.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Pedir cotización',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sin crear cuenta. Tus datos solo los verá ${widget.nombreMaestro} y se borran a los 90 días.',
                      style: TextStyle(color: context.colores.tintaSuave),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nombre,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      decoration: InputDecoration(
                        labelText: 'Tu nombre',
                        errorText: _errorDe('NOMBRE'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _contacto,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [
                        AutofillHints.telephoneNumber,
                        AutofillHints.email,
                      ],
                      decoration: InputDecoration(
                        labelText: 'Teléfono o correo',
                        helperText: 'Para que el maestro te responda',
                        errorText: _errorDe('CONTACTO'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _colonia,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Colonia (opcional)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descripcion,
                      maxLines: 4,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: '¿Qué necesitas?',
                        hintText: 'Ej. Se gotea el tinaco y quiero cambiar la válvula',
                        errorText: _errorDe('DESCRIPCION'),
                      ),
                    ),
                    // Campo trampa: fuera de la vista, del foco y de los lectores de pantalla.
                    Offstage(
                      child: ExcludeSemantics(
                        child: TextField(
                          controller: _trampa,
                          enableInteractiveSelection: false,
                          canRequestFocus: false,
                        ),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _aviso,
                      onChanged: (v) => setState(() => _aviso = v ?? false),
                      title: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Acepto el '),
                          InkWell(
                            onTap: () => context.push('/aviso'),
                            child: Text(
                              'aviso de privacidad',
                              style: TextStyle(
                                color: context.colores.primario,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: _errorDe('AVISO') == null
                          ? null
                          : Text(
                              _errorDe('AVISO')!,
                              style: TextStyle(color: context.colores.peligro),
                            ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _error!,
                        style: TextStyle(color: context.colores.peligro),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _enviando ? null : _enviar,
                      icon: _enviando
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: const Text('Enviar solicitud'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
