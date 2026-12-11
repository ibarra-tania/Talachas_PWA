import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/catalogos.dart';
import '../../../core/config/env.dart';
import '../../../core/di/injector.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/breakpoints.dart';
import '../../../core/ui/sello.dart';
import '../../../core/ui/skeleton.dart';
import '../../contacto/acciones_contacto.dart';
import '../domain/perfil_publico.dart';
import 'perfil_cubit.dart';
import 'widgets/tarjeta_maestro.dart';

/// Perfil público del maestro (PWA, compartible por WhatsApp — HU-07).
///
/// Diseño adaptativo:
/// * Compacto (< 600 dp): una columna.
/// * Medio (600–1023 dp): cabecera ancha + galería de 3 columnas.
/// * Expandido (≥ 1024 dp): tarjeta lateral fija + contenido a la derecha.
class PerfilPublicoPage extends StatelessWidget {
  /// Crea la página.
  const PerfilPublicoPage({super.key, required this.slug});

  /// Slug de la URL `/m/<slug>`.
  final String slug;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PerfilCubit(sl())..cargar(slug),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Talachas'),
          actions: [
            TextButton.icon(
              onPressed: () => context.canPop()
                  ? context.pop()
                  : context.go(kIsWeb ? '/' : '/directorio'),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Buscar maestros'),
            ),
          ],
        ),
        body: BlocBuilder<PerfilCubit, PerfilVista>(
          builder: (context, estado) => switch (estado) {
            null => const _PerfilSkeleton(),
            PerfilNoEncontrado() => const _Vacio(
              'Este perfil no existe o ya no es público.',
            ),
            PerfilSinDatos() => const _Vacio(
              'Sin conexión. Abre este perfil con internet al menos una vez.',
            ),
            PerfilDisponible(:final perfil, :final obsoleto) => _Perfil(
              perfil: perfil,
              obsoleto: obsoleto,
            ),
          },
        ),
      ),
    );
  }
}

class _Perfil extends StatelessWidget {
  const _Perfil({required this.perfil, required this.obsoleto});

  final PerfilPublico perfil;
  final bool obsoleto;

  @override
  Widget build(BuildContext context) {
    final clase = context.claseTamano;
    final cabecera = _Cabecera(perfil: perfil);
    final contenido = <Widget>[
      if (obsoleto)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 16,
                color: context.colores.tintaSuave,
              ),
              const SizedBox(width: 6),
              Text(
                'Mostrando la última copia guardada',
                style: TextStyle(color: context.colores.tintaSuave),
              ),
            ],
          ),
        ),
      _Seccion('Trabajos verificados (${perfil.trabajosVerificados})'),
      // Móvil: lista de fichas a todo el ancho (fotos grandes, legibles).
      // Tableta/escritorio: rejilla con columnas según el ancho disponible.
      _Galeria(
        trabajos: perfil.trabajos,
        enRejilla: clase != ClaseTamano.compacta,
      ),
      const SizedBox(height: 24),
      _Seccion('Reseñas de clientes (${perfil.numResenas})'),
      if (perfil.resenas.isEmpty)
        Text(
          'Aún no tiene reseñas.',
          style: TextStyle(color: context.colores.tintaSuave),
        )
      else
        for (final r in perfil.resenas) _Resena(r),
    ];

    if (clase == ClaseTamano.expandida) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 380,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: cabecera,
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: contenido,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [cabecera, const SizedBox(height: 24), ...contenido],
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.perfil});

  final PerfilPublico perfil;

  Future<void> _compartir() async {
    final enlace = perfil.enlace(Env.publicBaseUrl);
    final texto =
        'Mira los trabajos verificados de ${perfil.nombre} en Talachas: $enlace';
    await launchUrl(
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(texto)}'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Mismas etiquetas Hero que la tarjeta del directorio: el avatar "vuela".
                          AvatarMaestro(perfil, tamano: 72),
                          const SizedBox(height: 14),
                          Semantics(
                            header: true,
                            child: NombreMaestro(
                              perfil,
                              estilo: t.headlineMedium,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              oficios[perfil.oficio] ?? perfil.oficio,
                              if (perfil.colonia != null ||
                                  perfil.municipio != null)
                                'en ${[perfil.colonia, perfil.municipio].whereType<String>().join(', ')}',
                            ].whereType<String>().join(' '),
                            style: t.bodyLarge?.copyWith(
                              color: context.colores.tintaSuave,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // La pieza de identidad: el sello con los trabajos que confirmaron sus clientes.
                    if (perfil.verificado)
                      Sello(
                        tamano: 118,
                        semilla: perfil.slug,
                        centro: '${perfil.trabajosVerificados}',
                        arriba: perfil.trabajosVerificados == 1
                            ? 'TRABAJO VERIFICADO'
                            : 'TRABAJOS VERIFICADOS',
                        etiquetaAccesible:
                            'Trabajos verificados por sus clientes',
                      ),
                  ],
                ),
                if (perfil.insigniaAvalado) ...[
                  const SizedBox(height: 14),
                  _Insignia(
                    Icons.workspace_premium_rounded,
                    'Avalado por otros maestros',
                    context.colores.primario,
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    _Dato(
                      perfil.reputacionVisible,
                      perfil.numResenas == 0
                          ? 'sin reseñas aún'
                          : 'de 5 en reseñas',
                    ),
                    _Dato(
                      '${perfil.numResenas}',
                      perfil.numResenas == 1 ? 'reseña' : 'reseñas',
                    ),
                    _Dato(
                      '${perfil.numAvales}',
                      perfil.numAvales == 1 ? 'aval' : 'avales',
                    ),
                  ],
                ),
                if (perfil.bio != null) ...[
                  const SizedBox(height: 16),
                  Text(perfil.bio!),
                ],
                const SizedBox(height: 20),
                // CTA principal: contactar sin crear cuenta.
                AccionesContacto(
                  slug: perfil.slug,
                  nombre: perfil.nombre,
                  aceptaWhatsapp: perfil.aceptaWhatsapp,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: _compartir,
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: const Text('Compartir'),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () =>
                            context.push('/m/${perfil.slug}/confirmar'),
                        icon: const Icon(Icons.pin_rounded, size: 18),
                        label: const Text('Tengo un código'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Galeria extends StatelessWidget {
  const _Galeria({required this.trabajos, required this.enRejilla});

  final List<TrabajoPublico> trabajos;
  final bool enRejilla;

  @override
  Widget build(BuildContext context) {
    if (trabajos.isEmpty) {
      return Text(
        'Aún no hay trabajos verificados.',
        style: TextStyle(color: context.colores.tintaSuave),
      );
    }
    final fecha = DateFormat.yMMMd('es_MX');
    Widget ficha(int i) {
      final t = trabajos[i];
      final foto = t.fotos.isEmpty
          ? ColoredBox(
              color: context.colores.superficieAlta,
              child: Center(
                child: Icon(
                  Icons.handyman_rounded,
                  color: context.colores.borde,
                  size: 40,
                ),
              ),
            )
          : Image.network(
              t.fotos.first,
              fit: BoxFit.cover,
              cacheWidth: 720,
              semanticLabel: 'Foto del trabajo ${t.titulo}',
              frameBuilder: (_, child, frame, sync) => AnimatedOpacity(
                opacity: sync || frame != null ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                child: child,
              ),
              loadingBuilder: (_, child, p) =>
                  p == null ? child : const Skeleton(height: double.infinity),
              errorBuilder: (_, _, _) => Icon(
                Icons.broken_image_outlined,
                color: context.colores.borde,
              ),
            );
      final texto = Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.titulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.verified_rounded,
                  size: 14,
                  color: context.colores.sello,
                ),
                const SizedBox(width: 4),
                Text(
                  'Confirmado ${fecha.format(t.verificadoEn.toLocal())}',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.colores.tintaSuave,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sin fotos públicas (el maestro no autorizó publicarlas), en lista no se deja un hueco.
            if (enRejilla)
              Expanded(child: foto)
            else if (t.fotos.isNotEmpty)
              AspectRatio(aspectRatio: 16 / 10, child: foto),
            texto,
          ],
        ),
      );
    }

    if (!enRejilla) {
      return Column(
        children: [
          for (var i = 0; i < trabajos.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ficha(i),
            ),
        ],
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: trabajos.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 300,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemBuilder: (_, i) => ficha(i),
    );
  }
}

class _Resena extends StatelessWidget {
  const _Resena(this.r);

  final ResenaPublica r;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: '${r.calificacion} de 5 estrellas',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                        i <= r.calificacion
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 18,
                        color: context.colores.primario,
                      ),
                    const SizedBox(width: 8),
                    Text(
                      'Cliente verificado',
                      style: TextStyle(
                        color: context.colores.tintaSuave,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (r.comentario != null) ...[
              const SizedBox(height: 6),
              Text(r.comentario!),
            ],
          ],
        ),
      ),
    ),
  );
}

class _Insignia extends StatelessWidget {
  const _Insignia(this.icono, this.texto, this.color);

  final IconData icono;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          texto,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );
}

class _Dato extends StatelessWidget {
  const _Dato(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              valor,
              style: AppTheme.rotulo(
                const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
          ],
        ),
        Text(
          etiqueta,
          style: TextStyle(fontSize: 13, color: context.colores.tintaSuave),
        ),
      ],
    ),
  );
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      header: true,
      child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class _Vacio extends StatelessWidget {
  const _Vacio(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        texto,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.colores.tintaSuave),
      ),
    ),
  );
}

class _PerfilSkeleton extends StatelessWidget {
  const _PerfilSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: const [
      Row(
        children: [
          Skeleton.circulo(size: 72),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              children: [
                Skeleton(height: 22),
                SizedBox(height: 8),
                Skeleton(height: 14),
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: 24),
      Skeleton(height: 52),
      SizedBox(height: 24),
      Row(
        children: [
          Expanded(child: Skeleton(height: 180)),
          SizedBox(width: 12),
          Expanded(child: Skeleton(height: 180)),
        ],
      ),
    ],
  );
}
