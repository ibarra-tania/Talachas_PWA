import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/injector.dart';
import '../../../core/error/result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/breakpoints.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/ui/componentes.dart';
import '../../../core/ui/skeleton.dart';
import '../../../core/ui/web/estructura_web.dart';
import '../../perfil/data/mi_perfil_repository.dart';
import '../../perfil/domain/mi_perfil.dart';
import '../data/cuenta_repository.dart';
import 'direcciones_cubit.dart';
import 'secciones/seccion_ajustes.dart';
import 'secciones/seccion_direcciones.dart';
import 'secciones/seccion_perfil.dart';

/// Secciones de `/cuenta/<seccion>`.
enum SeccionCuenta {
  /// Datos del perfil.
  perfil('Perfil', Icons.person_outline_rounded),

  /// Direcciones guardadas.
  direcciones('Direcciones', Icons.place_outlined),

  /// Acceso, apariencia, privacidad y borrado.
  ajustes('Ajustes', Icons.tune_rounded);

  const SeccionCuenta(this.titulo, this.icono);

  /// Texto de la navegación.
  final String titulo;

  /// Ícono de la navegación.
  final IconData icono;

  /// Lee el segmento de la URL.
  static SeccionCuenta desde(String? v) =>
      values.firstWhere((s) => s.name == v, orElse: () => perfil);
}

/// Cuenta en la web: navegación lateral en escritorio y pestañas en móvil.
class CuentaPage extends StatefulWidget {
  /// Crea la página.
  const CuentaPage({super.key, this.seccion = SeccionCuenta.perfil});

  /// Sección abierta.
  final SeccionCuenta seccion;

  @override
  State<CuentaPage> createState() => _CuentaPageState();
}

class _CuentaPageState extends State<CuentaPage> {
  final _perfiles = sl<MiPerfilRepository>();
  late final _direcciones = DireccionesCubit(sl<CuentaRepository>());
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
    unawaited(_direcciones.cargar());
  }

  Future<void> _cargar() async {
    final r = await _perfiles.refrescar();
    if (!mounted) return;
    setState(() => _error = r is Err<MiPerfil> ? r.failure.mensaje : null);
  }

  @override
  void dispose() {
    unawaited(_direcciones.close());
    super.dispose();
  }

  void _ir(SeccionCuenta s) => context.go('/cuenta/${s.name}');

  @override
  Widget build(BuildContext context) {
    final amplio = context.claseTamano == ClaseTamano.expandida;
    final ancho = MediaQuery.sizeOf(context).width;
    final t = Theme.of(context).textTheme;

    return BlocProvider.value(
      value: _direcciones,
      child: Scaffold(
        body: Column(
          children: [
            EncabezadoWeb(
              acciones: [
                TextButton(
                  onPressed: () => context.go('/directorio'),
                  child: const Text('Directorio'),
                ),
              ],
            ),
            Expanded(
              child: ValueListenableBuilder<MiPerfil?>(
                valueListenable: _perfiles.actual,
                builder: (context, perfil, _) {
                  final contenido = perfil == null
                      ? (_error == null
                            ? const _Cargando()
                            : _ErrorCarga(
                                mensaje: _error!,
                                alReintentar: _cargar,
                              ))
                      : switch (widget.seccion) {
                          SeccionCuenta.perfil => SeccionPerfil(
                            key: ValueKey(perfil.id),
                            perfil: perfil,
                          ),
                          SeccionCuenta.direcciones =>
                            const SeccionDirecciones(),
                          SeccionCuenta.ajustes => const SeccionAjustes(),
                        };
                  final titulo = Semantics(
                    header: true,
                    child: Text(widget.seccion.titulo, style: t.headlineLarge),
                  );

                  if (!amplio) {
                    return Column(
                      children: [
                        _Pestanas(actual: widget.seccion, alElegir: _ir),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                              Espacio.margen(ancho),
                              Espacio.s3,
                              Espacio.margen(ancho),
                              Espacio.s6,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                titulo,
                                const SizedBox(height: Espacio.s3),
                                contenido,
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: Espacio.anchoMaximo,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: Espacio.margen(ancho),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 256,
                              child: _Lateral(
                                perfil: perfil,
                                actual: widget.seccion,
                                alElegir: _ir,
                              ),
                            ),
                            const SizedBox(width: Espacio.s6),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.symmetric(
                                  vertical: Espacio.s6,
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 720,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      titulo,
                                      const SizedBox(height: Espacio.s4),
                                      contenido,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Lateral extends StatelessWidget {
  const _Lateral({
    required this.perfil,
    required this.actual,
    required this.alElegir,
  });

  final MiPerfil? perfil;
  final SeccionCuenta actual;
  final ValueChanged<SeccionCuenta> alElegir;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final repo = sl<MiPerfilRepository>();
    final url = repo.urlFoto(perfil);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Espacio.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (perfil != null) ...[
            Row(
              children: [
                if (url == null)
                  AvatarIniciales(perfil!.nombre, tamano: 48)
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(48 * 0.28),
                    child: Image.network(
                      url,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      cacheWidth: 96,
                      semanticLabel: 'Tu foto',
                    ),
                  ),
                const SizedBox(width: Espacio.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        perfil!.nombre,
                        style: t.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        perfil!.esMaestro ? 'Maestro' : 'Cliente',
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (perfil!.esMaestro) ...[
              const SizedBox(height: Espacio.s2),
              OutlinedButton.icon(
                onPressed: () => context.push('/m/${perfil!.slug}'),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Ver mi perfil público'),
              ),
            ],
            const SizedBox(height: Espacio.s3),
            Divider(color: c.borde),
            const SizedBox(height: Espacio.s2),
          ],
          for (final s in SeccionCuenta.values)
            _ItemLateral(
              seccion: s,
              activo: s == actual,
              alTocar: () => alElegir(s),
            ),
        ],
      ),
    );
  }
}

class _ItemLateral extends StatelessWidget {
  const _ItemLateral({
    required this.seccion,
    required this.activo,
    required this.alTocar,
  });

  final SeccionCuenta seccion;
  final bool activo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espacio.s05),
      child: Semantics(
        selected: activo,
        button: true,
        child: Material(
          color: activo ? c.superficie : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radios.control),
            side: BorderSide(color: activo ? c.borde : Colors.transparent),
          ),
          child: InkWell(
            onTap: alTocar,
            borderRadius: BorderRadius.circular(Radios.control),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: Espacio.s2),
              child: Row(
                children: [
                  Icon(
                    seccion.icono,
                    size: 22,
                    color: activo ? c.tinta : c.tintaSuave,
                  ),
                  const SizedBox(width: Espacio.s2),
                  Text(
                    seccion.titulo,
                    style: TextStyle(
                      fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
                      color: activo ? c.tinta : c.tintaSuave,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pestanas extends StatelessWidget {
  const _Pestanas({required this.actual, required this.alElegir});

  final SeccionCuenta actual;
  final ValueChanged<SeccionCuenta> alElegir;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    key: ValueKey(actual),
    length: SeccionCuenta.values.length,
    initialIndex: actual.index,
    child: TabBar(
      onTap: (i) => alElegir(SeccionCuenta.values[i]),
      indicatorSize: TabBarIndicatorSize.tab,
      tabs: [for (final s in SeccionCuenta.values) Tab(text: s.titulo)],
    ),
  );
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Skeleton(height: 96, width: 96, radius: 27),
      SizedBox(height: Espacio.s3),
      Skeleton(height: 56),
      SizedBox(height: Espacio.s2),
      Skeleton(height: 56),
      SizedBox(height: Espacio.s2),
      Skeleton(height: 120),
    ],
  );
}

class _ErrorCarga extends StatelessWidget {
  const _ErrorCarga({required this.mensaje, required this.alReintentar});

  final String mensaje;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AvisoInfo(
        icono: Icons.cloud_off_rounded,
        color: context.colores.peligro,
        texto: mensaje,
      ),
      const SizedBox(height: Espacio.s2),
      OutlinedButton(onPressed: alReintentar, child: const Text('Reintentar')),
    ],
  );
}
