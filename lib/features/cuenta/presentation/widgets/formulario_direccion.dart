import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/direccion.dart';

/// Abre el formulario de dirección: diálogo en escritorio, hoja a pantalla
/// completa en móvil. Devuelve `true` si se guardó.
Future<bool> editarDireccion(
  BuildContext context, {
  Direccion? inicial,
  required Future<Result<Direccion>> Function(Direccion) guardar,
}) async {
  final formulario = _FormularioDireccion(inicial: inicial, guardar: guardar);
  final r = context.claseTamano == ClaseTamano.compacta
      ? await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => formulario,
        )
      : await showDialog<bool>(
          context: context,
          builder: (_) => Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600, maxHeight: 760),
              child: formulario,
            ),
          ),
        );
  return r ?? false;
}

/// Captura manual estructurada (calle, números, colonia, CP, municipio,
/// estado y referencias). La fase 2 agrega "Usar mi ubicación" arriba de
/// estos mismos campos: el GPS los prellena y la persona los corrige.
class _FormularioDireccion extends StatefulWidget {
  const _FormularioDireccion({required this.inicial, required this.guardar});

  final Direccion? inicial;
  final Future<Result<Direccion>> Function(Direccion) guardar;

  @override
  State<_FormularioDireccion> createState() => _FormularioDireccionState();
}

class _FormularioDireccionState extends State<_FormularioDireccion> {
  final _form = GlobalKey<FormState>();
  late final _etiqueta = TextEditingController(
    text: widget.inicial?.etiqueta ?? 'Casa',
  );
  late final _calle = TextEditingController(text: widget.inicial?.calle);
  late final _ext = TextEditingController(text: widget.inicial?.numeroExterior);
  late final _int = TextEditingController(text: widget.inicial?.numeroInterior);
  late final _colonia = TextEditingController(text: widget.inicial?.colonia);
  late final _cp = TextEditingController(text: widget.inicial?.codigoPostal);
  late final _municipio = TextEditingController(
    text: widget.inicial?.municipio,
  );
  late final _estado = TextEditingController(text: widget.inicial?.estado);
  late final _referencias = TextEditingController(
    text: widget.inicial?.referencias,
  );
  bool _guardando = false;
  String? _error;

  static const _sugerencias = ['Casa', 'Trabajo', 'Taller', 'Obra'];

  @override
  void dispose() {
    for (final c in [
      _etiqueta,
      _calle,
      _ext,
      _int,
      _colonia,
      _cp,
      _municipio,
      _estado,
      _referencias,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _requerido(String? v, String campo, {int min = 2}) =>
      (v ?? '').trim().length < min ? 'Escribe $campo.' : null;

  Future<void> _guardar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final i = widget.inicial;
    final d = Direccion(
      id: i?.id,
      etiqueta: _etiqueta.text,
      calle: _calle.text,
      numeroExterior: _ext.text,
      numeroInterior: _int.text,
      colonia: _colonia.text,
      codigoPostal: _cp.text,
      municipio: _municipio.text,
      estado: _estado.text,
      referencias: _referencias.text,
      // Si venía del GPS y se editó el texto, se conserva la coordenada pero se marca.
      latitud: i?.latitud,
      longitud: i?.longitud,
      precisionM: i?.precisionM,
      fuente: i == null || i.fuente == FuenteDireccion.manual
          ? FuenteDireccion.manual
          : FuenteDireccion.gpsEditada,
    );
    final r = await widget.guardar(d);
    if (!mounted) return;
    setState(() => _guardando = false);
    switch (r) {
      case Ok():
        Navigator.pop(context, true);
      case Err(:final failure):
        setState(() => _error = failure.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final compacto = context.claseTamano == ClaseTamano.compacta;

    Widget par(Widget a, Widget b) => compacto
        ? Column(
            children: [
              a,
              const SizedBox(height: Espacio.s2),
              b,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: Espacio.s2),
              Expanded(child: b),
            ],
          );

    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Espacio.s3,
              Espacio.s3,
              Espacio.s1,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.inicial == null
                        ? 'Agregar dirección'
                        : 'Editar dirección',
                    style: t.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context, false),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Espacio.s3),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _etiqueta,
                      maxLength: 40,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de la dirección',
                        counterText: '',
                      ),
                      validator: (v) =>
                          _requerido(v, 'un nombre corto', min: 1),
                    ),
                    const SizedBox(height: Espacio.s1),
                    Wrap(
                      spacing: Espacio.s1,
                      children: [
                        for (final s in _sugerencias)
                          ChoiceChip(
                            label: Text(s),
                            selected: _etiqueta.text == s,
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              color: _etiqueta.text == s ? c.fondo : c.tinta,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) =>
                                setState(() => _etiqueta.text = s),
                          ),
                      ],
                    ),
                    const SizedBox(height: Espacio.s3),
                    TextFormField(
                      controller: _calle,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.streetAddressLine1],
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'Calle',
                        counterText: '',
                      ),
                      validator: (v) => _requerido(v, 'la calle'),
                    ),
                    const SizedBox(height: Espacio.s2),
                    // Números y CP en una fila: son cortos y van juntos en un sobre.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _ext,
                            maxLength: 20,
                            decoration: const InputDecoration(
                              labelText: 'Número',
                              hintText: '45 o S/N',
                              counterText: '',
                            ),
                            validator: (v) =>
                                _requerido(v, 'el número', min: 1),
                          ),
                        ),
                        const SizedBox(width: Espacio.s2),
                        Expanded(
                          child: TextFormField(
                            controller: _int,
                            maxLength: 20,
                            decoration: const InputDecoration(
                              labelText: 'Interior',
                              helperText: 'Opcional',
                              counterText: '',
                            ),
                          ),
                        ),
                        const SizedBox(width: Espacio.s2),
                        Expanded(
                          child: TextFormField(
                            controller: _cp,
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.postalCode],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(5),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'C. P.',
                            ),
                            validator: (v) =>
                                RegExp(r'^\d{5}$').hasMatch(v ?? '')
                                ? null
                                : 'Son 5 dígitos.',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Espacio.s2),
                    par(
                      TextFormField(
                        controller: _colonia,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Colonia o barrio',
                          counterText: '',
                        ),
                        validator: (v) => _requerido(v, 'la colonia'),
                      ),
                      TextFormField(
                        controller: _municipio,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.addressCity],
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Municipio o alcaldía',
                          counterText: '',
                        ),
                        validator: (v) => _requerido(v, 'el municipio'),
                      ),
                    ),
                    const SizedBox(height: Espacio.s2),
                    TextFormField(
                      controller: _estado,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.addressState],
                      maxLength: 60,
                      decoration: const InputDecoration(
                        labelText: 'Estado',
                        helperText: 'Opcional',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: Espacio.s2),
                    TextFormField(
                      controller: _referencias,
                      maxLength: 280,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Referencias',
                        hintText:
                            'Portón verde, junto a la tienda de la esquina',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: Espacio.s1),
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: c.tintaSuave,
                        ),
                        const SizedBox(width: Espacio.s1),
                        Expanded(
                          child: Text(
                            'Solo tú ves tus direcciones.',
                            style: t.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: Espacio.s2),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: TextStyle(color: c.peligro),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.borde)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Espacio.s2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: Espacio.s1),
                  FilledButton(
                    onPressed: _guardando ? null : _guardar,
                    child: Text(
                      _guardando ? 'Guardando…' : 'Guardar dirección',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
