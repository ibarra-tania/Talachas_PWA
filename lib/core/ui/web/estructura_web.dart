import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';

/// Contenedor de sección: ancho máximo de 1200, margen lateral según la
/// ventana y ritmo vertical de la retícula de 8 pt (64 móvil / 96 escritorio).
class Seccion extends StatelessWidget {
  /// Crea la sección.
  const Seccion({super.key, required this.child, this.fondo, this.arriba, this.abajo, this.bordeSuperior = false});

  /// Contenido.
  final Widget child;

  /// Color de la banda (por omisión, transparente).
  final Color? fondo;

  /// Aire superior (por omisión, el ritmo de sección).
  final double? arriba;

  /// Aire inferior (por omisión, el ritmo de sección).
  final double? abajo;

  /// Divisor de 1 px arriba.
  final bool bordeSuperior;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final ritmo = ancho >= 1024 ? Espacio.s12 : Espacio.s8;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fondo,
        border: bordeSuperior ? Border(top: BorderSide(color: context.colores.borde)) : null,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(Espacio.margen(ancho), arriba ?? ritmo, Espacio.margen(ancho), abajo ?? ritmo),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Espacio.anchoMaximo),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Nombre de la marca. Sin isotipo inventado: la palabra es la marca.
class Marca extends StatelessWidget {
  /// Crea la marca.
  const Marca({super.key, this.tamano = 24, this.alTocar});

  /// Tamaño de letra.
  final double tamano;

  /// Acción (por omisión, ir a la portada).
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: 'Talachas, ir al inicio',
    child: InkWell(
      onTap: alTocar ?? () => context.go('/'),
      borderRadius: BorderRadius.circular(Radios.control),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Espacio.s1),
        child: ExcludeSemantics(
          child: Text(
            'Talachas',
            style: AppTheme.rotulo(
              TextStyle(
                fontSize: tamano,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: context.colores.tinta,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Encabezado de las páginas públicas de la web (landing, acceso, cuenta).
///
/// Escritorio: marca, navegación de la portada y acciones. Móvil: marca y
/// acciones; la navegación por secciones vive en el cuerpo de la página.
class EncabezadoWeb extends StatelessWidget {
  /// Crea el encabezado.
  const EncabezadoWeb({super.key, this.enlaces = const [], this.acciones = const []});

  /// Enlaces de navegación (solo en escritorio).
  final List<EnlaceNav> enlaces;

  /// Botones a la derecha.
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final amplio = context.claseTamano == ClaseTamano.expandida;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: context.colores.fondo,
          border: Border(bottom: BorderSide(color: context.colores.borde)),
        ),
        padding: EdgeInsets.symmetric(horizontal: Espacio.margen(ancho)),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Espacio.anchoMaximo),
            child: Row(
              children: [
                const Marca(),
                if (amplio && enlaces.isNotEmpty) ...[
                  const SizedBox(width: Espacio.s4),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [for (final e in enlaces) _Enlace(e)]),
                    ),
                  ),
                ] else
                  const Spacer(),
                Flexible(
                  fit: FlexFit.loose,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (i, a) in acciones.indexed) ...[if (i > 0) const SizedBox(width: Espacio.s1), a],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Enlace del encabezado.
class EnlaceNav {
  /// Crea el enlace.
  const EnlaceNav(this.texto, this.alTocar);

  /// Texto visible.
  final String texto;

  /// Acción.
  final VoidCallback alTocar;
}

class _Enlace extends StatelessWidget {
  const _Enlace(this.e);

  final EnlaceNav e;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: e.alTocar,
    style:
        TextButton.styleFrom(
          foregroundColor: context.colores.tintaSuave,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, decoration: TextDecoration.none),
        ).copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.hovered) || s.contains(WidgetState.focused)
                ? context.colores.tinta
                : context.colores.tintaSuave,
          ),
        ),
    child: Text(e.texto),
  );
}

/// Pie de página de la web.
class PieWeb extends StatelessWidget {
  /// Crea el pie.
  const PieWeb({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final expandido = context.claseTamano == ClaseTamano.expandida;
    Widget columna(String titulo, List<(String, String)> enlaces) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: t.labelMedium?.copyWith(color: c.tintaSuave)),
        const SizedBox(height: Espacio.s1),
        for (final (texto, ruta) in enlaces)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Espacio.s05),
            child: Semantics(
              link: true,
              child: InkWell(
                onTap: () => context.go(ruta),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Espacio.s05),
                  child: Text(texto, style: t.bodyMedium),
                ),
              ),
            ),
          ),
      ],
    );

    final columnas = [
      columna('Buscar', [('Directorio de maestros', '/directorio'), ('Confirmar un trabajo', '/confirmar')]),
      columna('Tu cuenta', [('Entrar', '/entrar'), ('Crear cuenta', '/registro'), ('Descargar la app', '/descargar')]),
      columna('Legal', [('Aviso de privacidad', '/aviso')]),
    ];

    return Seccion(
      fondo: c.fondoAlterno,
      bordeSuperior: true,
      arriba: Espacio.s6,
      abajo: Espacio.s6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flex(
            direction: expandido ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: expandido ? 360 : double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Marca(tamano: 21),
                    const SizedBox(height: Espacio.s1),
                    Text(
                      'Maestros de oficio con trabajos confirmados por sus clientes.',
                      style: t.bodyMedium?.copyWith(color: c.tintaSuave),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Espacio.s6, height: Espacio.s4),
              if (!expandido)
                Wrap(spacing: Espacio.s6, runSpacing: Espacio.s3, children: columnas)
              else
                for (final col in columnas) ...[Expanded(child: col)],
            ],
          ),
          const SizedBox(height: Espacio.s6),
          Divider(color: c.borde),
          const SizedBox(height: Espacio.s3),
          Text('© ${DateTime.now().year} Talachas. Hecho en México.', style: t.bodySmall),
        ],
      ),
    );
  }
}
