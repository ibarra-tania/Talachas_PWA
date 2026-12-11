import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Renderiza el subconjunto de Markdown que usa el aviso de privacidad:
/// títulos (`#`, `##`, `###`), listas (`-`, `1.`), párrafos y **negritas**.
///
/// Se evita una dependencia completa de Markdown: el aviso lo redacta el
/// equipo y este subconjunto basta para que se lea como documento y no como
/// texto con símbolos sueltos.
class MarkdownSimple extends StatelessWidget {
  /// Crea el widget.
  const MarkdownSimple(this.texto, {super.key});

  /// Contenido en Markdown.
  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bloques = <Widget>[];
    final parrafo = <String>[];

    void cerrarParrafo() {
      if (parrafo.isEmpty) return;
      bloques.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _TextoEnLinea(
            parrafo.join(' '),
            estilo: t.bodyMedium!.copyWith(height: 1.5),
          ),
        ),
      );
      parrafo.clear();
    }

    for (final linea in texto.split('\n').map((l) => l.trimRight())) {
      final l = linea.trimLeft();
      if (l.isEmpty) {
        cerrarParrafo();
      } else if (l.startsWith('#')) {
        cerrarParrafo();
        final nivel = RegExp('^#+').firstMatch(l)!.group(0)!.length;
        final contenido = l.substring(nivel).trim();
        bloques.add(
          Padding(
            padding: EdgeInsets.only(top: bloques.isEmpty ? 0 : 14, bottom: 8),
            child: nivel == 1
                ? Text(
                    contenido,
                    style: t.titleLarge?.copyWith(
                      color: context.colores.primario,
                    ),
                  )
                : Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        color: context.colores.primario,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          contenido,
                          style: t.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      } else if (RegExp(r'^(-|\*|\d+\.)\s').hasMatch(l)) {
        cerrarParrafo();
        final m = RegExp(r'^(-|\*|\d+\.)\s+(.*)$').firstMatch(l)!;
        final vineta = m.group(1)!;
        bloques.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: vineta.endsWith('.')
                      ? Text(
                          vineta,
                          style: TextStyle(
                            color: context.colores.primario,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Icon(
                            Icons.square_rounded,
                            size: 7,
                            color: context.colores.primario,
                          ),
                        ),
                ),
                Expanded(
                  child: _TextoEnLinea(
                    m.group(2)!,
                    estilo: t.bodyMedium!.copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        parrafo.add(l);
      }
    }
    cerrarParrafo();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: bloques,
    );
  }
}

/// Texto con `**negritas**` en línea.
class _TextoEnLinea extends StatelessWidget {
  const _TextoEnLinea(this.texto, {required this.estilo});

  final String texto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    final partes = texto.split('**');
    return Text.rich(
      TextSpan(
        style: estilo,
        children: [
          for (var i = 0; i < partes.length; i++)
            TextSpan(
              text: partes[i],
              style: i.isOdd
                  ? TextStyle(
                      fontWeight: FontWeight.w800,
                      color: context.colores.tinta,
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}
