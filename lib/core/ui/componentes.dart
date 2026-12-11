import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Título de sección con la barra ámbar de rotulación de obra.
class TituloSeccion extends StatelessWidget {
  /// Crea el título.
  const TituloSeccion(this.texto, {super.key, this.accion});

  /// Texto (se muestra en mayúsculas).
  final String texto;

  /// Acción opcional a la derecha (p. ej. "VER TODOS").
  final Widget? accion;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            texto,
            style: AppTheme.rotulo(
              TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: context.colores.tinta,
                height: 1.1,
              ),
            ),
          ),
        ),
        ?accion,
      ],
    ),
  );
}

/// Pastilla de estado con ícono (verificado, pendiente, etc.).
class PastillaEstado extends StatelessWidget {
  /// Crea la pastilla.
  const PastillaEstado({
    super.key,
    required this.texto,
    required this.color,
    required this.icono,
    this.compacta = false,
  });

  /// Texto visible.
  final String texto;

  /// Color del estado.
  final Color color;

  /// Ícono del estado.
  final IconData icono;

  /// Versión pequeña para listas.
  final bool compacta;

  @override
  Widget build(BuildContext context) => Semantics(
    label: texto,
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: compacta ? 8 : 12,
        vertical: compacta ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: compacta ? 14 : 18, color: color),
          const SizedBox(width: 6),
          Text(
            texto,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: compacta ? 11.5 : 13,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Indicador numérico (tablero de Inicio y Perfil). Pulsable si [onTap].
class TarjetaMetrica extends StatelessWidget {
  /// Crea la métrica.
  const TarjetaMetrica({
    super.key,
    required this.valor,
    required this.etiqueta,
    required this.icono,
    required this.color,
    this.onTap,
  });

  /// Número a mostrar.
  final int valor;

  /// Descripción corta.
  final String etiqueta;

  /// Ícono.
  final IconData icono;

  /// Color de acento.
  final Color color;

  /// Acción al tocar.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$valor',
                    style: AppTheme.rotulo(
                      TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        color: color,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    etiqueta,
                    style: TextStyle(
                      color: context.colores.tintaSuave,
                      fontSize: 12.5,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            Icon(icono, color: color.withValues(alpha: 0.85), size: 26),
          ],
        ),
      ),
    ),
  );
}

/// Avatar con iniciales sobre ámbar (el perfil aún no admite foto en la app).
class AvatarIniciales extends StatelessWidget {
  /// Crea el avatar.
  const AvatarIniciales(this.nombre, {super.key, this.tamano = 48});

  /// Nombre del que se toman las iniciales.
  final String nombre;

  /// Diámetro.
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final palabras = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final iniciales = palabras.isEmpty
        ? '?'
        : (palabras.length == 1
                  ? palabras.first.substring(0, 1)
                  : '${palabras[0][0]}${palabras[1][0]}')
              .toUpperCase();
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // Neutro: el amarillo queda para acciones; las iniciales no compiten.
        color: context.colores.superficieAlta,
        borderRadius: BorderRadius.circular(tamano * 0.28),
        border: Border.all(color: context.colores.borde),
      ),
      child: Text(
        iniciales,
        style: AppTheme.rotulo(
          TextStyle(
            color: context.colores.tinta,
            fontWeight: FontWeight.w600,
            fontSize: tamano * 0.4,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );
  }
}

/// Recuadro informativo con ícono (ayuda contextual dentro de las pantallas).
class AvisoInfo extends StatelessWidget {
  /// Crea el aviso.
  const AvisoInfo({
    super.key,
    required this.texto,
    this.icono = Icons.info_outline_rounded,
    this.color,
    this.titulo,
  });

  /// Título opcional en negritas.
  final String? titulo;

  /// Texto.
  final String texto;

  /// Ícono.
  final IconData icono;

  /// Color de acento (por omisión, el texto secundario).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colores.tintaSuave;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (titulo != null) ...[
                  Text(
                    titulo!,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  texto,
                  style: TextStyle(
                    color: context.colores.tintaSuave,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
