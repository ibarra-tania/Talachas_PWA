import 'package:flutter/material.dart';

import '../../../../core/catalogos.dart';
import '../../../../core/theme/app_colors.dart';

/// Palabra subrayada dentro de la frase; al tocarla se elige el oficio.
class HuecoOficio extends StatelessWidget {
  /// Crea el selector.
  const HuecoOficio({
    super.key,
    required this.valor,
    required this.estilo,
    required this.onCambio,
  });

  /// Llave del oficio elegido (`null` = cualquiera).
  final String? valor;

  /// Estilo de la palabra.
  final TextStyle estilo;

  /// Al elegir otro oficio.
  final ValueChanged<String?> onCambio;

  static const _cualquiera = '';

  @override
  Widget build(BuildContext context) {
    final palabra = valor == null ? 'maestro' : oficios[valor]!.toLowerCase();
    return PopupMenuButton<String>(
      tooltip: 'Cambiar oficio',
      initialValue: valor ?? _cualquiera,
      onSelected: (v) => onCambio(v == _cualquiera ? null : v),
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: _cualquiera,
          child: Text('Cualquier oficio'),
        ),
        for (final e in oficios.entries.where((e) => e.key != 'otro'))
          PopupMenuItem(value: e.key, child: Text(e.value)),
      ],
      child: Semantics(
        button: true,
        label: 'Oficio: $palabra. Toca para cambiarlo',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: estilo.color ?? context.colores.tinta,
                  width: 2,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(palabra, style: estilo),
                Icon(
                  Icons.expand_more_rounded,
                  color: estilo.color ?? context.colores.tinta,
                  size: (estilo.fontSize ?? 32) * 0.8,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
