import 'package:flutter/material.dart';

import '../../../../core/catalogos.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/ui/componentes.dart';
import '../../../../core/ui/sello.dart';
import '../../../../core/ui/skeleton.dart';
import '../../domain/perfil_publico.dart';

/// Avatar del maestro envuelto en `Hero`: vuela de la tarjeta del directorio
/// a la cabecera del perfil al navegar.
class AvatarMaestro extends StatelessWidget {
  /// Crea el avatar.
  const AvatarMaestro(this.perfil, {super.key, this.tamano = 56});

  /// Maestro.
  final PerfilPublico perfil;

  /// Diámetro.
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final iniciales = AvatarIniciales(perfil.nombre, tamano: tamano);
    return Hero(
      tag: perfil.heroAvatar,
      child: perfil.fotoUrl == null
          ? iniciales
          : ClipRRect(
              borderRadius: BorderRadius.circular(tamano * 0.28),
              child: Image.network(
                perfil.fotoUrl!,
                width: tamano,
                height: tamano,
                fit: BoxFit.cover,
                cacheWidth: (tamano * 2).round(),
                semanticLabel: 'Foto de ${perfil.nombre}',
                errorBuilder: (_, _, _) => iniciales,
              ),
            ),
    );
  }
}

/// Nombre del maestro con `Hero` (el texto se desliza hasta el título del perfil).
class NombreMaestro extends StatelessWidget {
  /// Crea el nombre.
  const NombreMaestro(this.perfil, {super.key, this.estilo});

  /// Maestro.
  final PerfilPublico perfil;

  /// Estilo del texto.
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) => Hero(
    tag: perfil.heroNombre,
    // Material transparente: evita el parpadeo de estilo durante el vuelo.
    child: Material(
      type: MaterialType.transparency,
      child: Text(
        perfil.nombre,
        style: estilo,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}

/// Tarjeta de un maestro en el directorio público.
///
/// En lista (móvil) es una fila compacta; en rejilla (tableta/escritorio) es
/// una ficha vertical con más aire y la reputación destacada.
class TarjetaMaestro extends StatelessWidget {
  /// Crea la tarjeta.
  const TarjetaMaestro({
    super.key,
    required this.perfil,
    required this.enRejilla,
    required this.onTap,
    this.selloPropio,
  });

  /// Maestro.
  final PerfilPublico perfil;

  /// `true` si se pinta en la rejilla.
  final bool enRejilla;

  /// Al tocar.
  final VoidCallback onTap;

  /// Sustituye al sello calculado (la maqueta de la portada lo anima).
  final Widget? selloPropio;

  @override
  Widget build(BuildContext context) {
    final p = perfil;
    final oficio = oficios[p.oficio] ?? 'Maestro';
    final lugar = [p.colonia, p.municipio].whereType<String>().join(', ');
    final nombre = NombreMaestro(
      p,
      estilo: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
    );
    final insignias = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (p.insigniaAvalado)
          PastillaEstado(
            texto: 'Avalado',
            color: context.colores.primario,
            icono: Icons.workspace_premium_rounded,
            compacta: true,
          ),
        if (p.aceptaWhatsapp)
          PastillaEstado(
            texto: 'Responde por WhatsApp',
            color: context.colores.sello,
            icono: Icons.chat_rounded,
            compacta: true,
          ),
      ],
    );
    // El sello con el número de trabajos confirmados es la seña del maestro verificado.
    final sello =
        selloPropio ??
        (p.verificado
            ? Sello(
                tamano: enRejilla ? 76 : 58,
                semilla: p.slug,
                centro: '${p.trabajosVerificados}',
                arriba: p.trabajosVerificados == 1
                    ? 'TRABAJO VERIFICADO'
                    : 'TRABAJOS VERIFICADOS',
                etiquetaAccesible: 'Trabajos verificados',
              )
            : null);
    final reputacion = Semantics(
      label: p.numResenas == 0
          ? 'Maestro nuevo, sin reseñas'
          : 'Reputación ${p.reputacionVisible} de 5',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star_rounded, color: context.colores.alerta, size: 18),
            const SizedBox(width: 3),
            Text(
              p.numResenas == 0
                  ? 'Nuevo en Talachas'
                  : '${p.reputacionVisible} de 5, ${p.numResenas} reseñas',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
    final resumen = Text(
      oficio,
      style: TextStyle(color: context.colores.tintaSuave, fontSize: 13),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          hint: 'Abrir perfil',
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: enRejilla
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AvatarMaestro(p, tamano: 64),
                          const Spacer(),
                          ?sello,
                        ],
                      ),
                      const SizedBox(height: 12),
                      nombre,
                      const SizedBox(height: 4),
                      resumen,
                      if (lugar.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _Lugar(lugar),
                      ],
                      const SizedBox(height: 8),
                      reputacion,
                      const Spacer(),
                      insignias,
                    ],
                  )
                : Row(
                    children: [
                      AvatarMaestro(p),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            nombre,
                            const SizedBox(height: 2),
                            resumen,
                            if (lugar.isNotEmpty) _Lugar(lugar),
                            const SizedBox(height: 6),
                            reputacion,
                            const SizedBox(height: 8),
                            insignias,
                          ],
                        ),
                      ),
                      if (sello != null) ...[const SizedBox(width: 8), sello],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _Lugar extends StatelessWidget {
  const _Lugar(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.place_outlined, size: 14, color: context.colores.tintaSuave),
      const SizedBox(width: 3),
      Expanded(
        child: Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: context.colores.tintaSuave, fontSize: 13),
        ),
      ),
    ],
  );
}

/// Esqueleto con la misma silueta que [TarjetaMaestro] (sin saltos al cargar).
class TarjetaMaestroSkeleton extends StatelessWidget {
  /// Crea el esqueleto.
  const TarjetaMaestroSkeleton({super.key, required this.enRejilla});

  /// Forma de rejilla o de lista.
  final bool enRejilla;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: enRejilla
          ? const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 64, height: 64, radius: 18),
                SizedBox(height: 14),
                Skeleton(width: 180, height: 18),
                SizedBox(height: 8),
                Skeleton(width: 140, height: 13),
                Spacer(),
                Skeleton(width: 120, height: 22, radius: 100),
              ],
            )
          : const Row(
              children: [
                Skeleton(width: 56, height: 56, radius: 16),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Skeleton(height: 16),
                      SizedBox(height: 8),
                      Skeleton(width: 160, height: 13),
                    ],
                  ),
                ),
              ],
            ),
    ),
  );
}
