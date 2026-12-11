import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/env.dart';
import '../../../core/di/injector.dart';
import '../../../core/platform/puente_web.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/ui/avisos.dart';

/// "Descargar app" que se adapta al dispositivo del visitante:
///
/// | Dispositivo | Qué ofrece                                                      |
/// |-------------|-----------------------------------------------------------------|
/// | Android     | Instalar la PWA (diálogo de Chrome) o bajar el APK (`APK_URL`)   |
/// | iPhone/iPad | Pasos de Safari: Compartir → Agregar a pantalla de inicio       |
/// | Escritorio  | QR para abrir `/descargar` en el teléfono + instalar aquí        |
///
/// Si la web ya corre como app instalada, no se ofrece nada.
Future<void> mostrarOpcionesDescarga(BuildContext context) async {
  final puente = sl<PuenteWeb>();
  if (!kIsWeb) return;
  if (puente.estadoInstalacion == EstadoInstalacion.instalada) {
    Avisos.mostrar(
      context,
      'Ya estás usando Talachas como app en este dispositivo.',
    );
    return;
  }
  switch (puente.plataforma) {
    case PlataformaVisitante.escritorio:
      await showDialog<void>(
        context: context,
        builder: (_) => const _DialogoEscritorio(),
      );
    case PlataformaVisitante.android:
    case PlataformaVisitante.ios:
    case PlataformaVisitante.movil:
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _HojaMovil(plataforma: puente.plataforma),
      );
  }
}

/// `true` si tiene sentido mostrar "Descargar app" (web y no instalada).
bool get descargaDisponible =>
    kIsWeb && sl<PuenteWeb>().estadoInstalacion != EstadoInstalacion.instalada;

/// Estilo del botón de descarga.
enum EstiloBotonDescarga {
  /// Botón principal (amarillo).
  principal,

  /// Botón con contorno.
  contorno,

  /// Solo ícono (encabezado en móvil).
  icono,
}

/// Botón "Descargar app". Se oculta si la app ya está instalada.
class BotonDescarga extends StatelessWidget {
  /// Crea el botón.
  const BotonDescarga({
    super.key,
    this.estilo = EstiloBotonDescarga.contorno,
    this.texto = 'Descargar app',
  });

  /// Variante visual.
  final EstiloBotonDescarga estilo;

  /// Texto visible.
  final String texto;

  @override
  Widget build(BuildContext context) {
    if (!descargaDisponible) return const SizedBox.shrink();
    void tocar() => mostrarOpcionesDescarga(context);
    return switch (estilo) {
      EstiloBotonDescarga.principal => FilledButton.icon(
        onPressed: tocar,
        icon: const Icon(Icons.download_rounded, size: 20),
        label: Text(texto),
      ),
      EstiloBotonDescarga.contorno => OutlinedButton.icon(
        onPressed: tocar,
        icon: const Icon(Icons.download_rounded, size: 20),
        label: Text(texto),
      ),
      EstiloBotonDescarga.icono => IconButton(
        onPressed: tocar,
        tooltip: texto,
        icon: const Icon(Icons.download_rounded),
      ),
    };
  }
}

/// Franja discreta para el directorio: invita a instalar y se puede cerrar.
class AvisoDescarga extends StatefulWidget {
  /// Crea el aviso.
  const AvisoDescarga({super.key});

  @override
  State<AvisoDescarga> createState() => _AvisoDescargaState();
}

class _AvisoDescargaState extends State<AvisoDescarga> {
  bool _cerrado = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb)
      sl<PuenteWeb>().escucharInstalacion(
        () => mounted ? setState(() {}) : null,
      );
  }

  @override
  Widget build(BuildContext context) {
    final movil =
        kIsWeb && sl<PuenteWeb>().plataforma != PlataformaVisitante.escritorio;
    if (_cerrado || !descargaDisponible || !movil)
      return const SizedBox.shrink();
    final c = context.colores;
    return Container(
      margin: const EdgeInsets.only(top: Espacio.s3),
      padding: const EdgeInsets.fromLTRB(
        Espacio.s2,
        Espacio.s1,
        Espacio.s05,
        Espacio.s1,
      ),
      constraints: const BoxConstraints(maxWidth: 560),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(Radios.ficha),
        border: Border.all(color: c.borde),
      ),
      child: Row(
        children: [
          Icon(Icons.install_mobile_rounded, color: c.tinta),
          const SizedBox(width: Espacio.s2),
          const Expanded(
            child: Text(
              'Abre el directorio desde tu pantalla de inicio, como cualquier app.',
            ),
          ),
          TextButton(
            onPressed: () => mostrarOpcionesDescarga(context),
            child: const Text('Instalar'),
          ),
          IconButton(
            tooltip: 'Cerrar',
            icon: Icon(Icons.close_rounded, size: 20, color: c.tintaSuave),
            onPressed: () => setState(() => _cerrado = true),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Móvil
// -----------------------------------------------------------------------------

class _HojaMovil extends StatefulWidget {
  const _HojaMovil({required this.plataforma});

  final PlataformaVisitante plataforma;

  @override
  State<_HojaMovil> createState() => _HojaMovilState();
}

class _HojaMovilState extends State<_HojaMovil> {
  final _puente = sl<PuenteWeb>();
  bool _verPasos = false;

  bool get _ios => widget.plataforma == PlataformaVisitante.ios;
  bool get _apk =>
      widget.plataforma == PlataformaVisitante.android && Env.apkUrl.isNotEmpty;

  Future<void> _instalarPwa() async {
    if (_puente.estadoInstalacion == EstadoInstalacion.disponible) {
      final aceptada = await _puente.instalarApp();
      if (!mounted) return;
      Navigator.pop(context);
      if (aceptada)
        Avisos.mostrar(
          context,
          'Talachas se está instalando en tu pantalla de inicio.',
          tipo: TipoAviso.exito,
        );
    } else {
      setState(() => _verPasos = true);
    }
  }

  Future<void> _bajarApk() async {
    final ok = await launchUrl(
      Uri.parse(Env.apkUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted)
      Avisos.mostrar(
        context,
        'No se pudo abrir la descarga. Intenta desde Chrome.',
        tipo: TipoAviso.error,
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Espacio.s3,
          0,
          Espacio.s3,
          Espacio.s3,
        ),
        child: AnimatedSize(
          duration: Duracion.media,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Descarga Talachas', style: t.headlineSmall),
              const SizedBox(height: Espacio.s1),
              Text(
                _ios
                    ? 'En iPhone se instala desde Safari y queda en tu pantalla de inicio, sin pasar por la App Store.'
                    : (_apk
                          ? 'Elige cómo instalarla.'
                          : 'Queda en tu pantalla de inicio y abre como cualquier otra app.'),
                style: t.bodyMedium?.copyWith(color: c.tintaSuave),
              ),
              const SizedBox(height: Espacio.s3),
              if (_ios || _verPasos)
                _Pasos(ios: _ios)
              else ...[
                _Opcion(
                  icono: Icons.install_mobile_rounded,
                  titulo: 'Instalar desde el navegador',
                  detalle: 'Pesa poco, se actualiza sola y abre el directorio sin conexión.',
                  accion: 'Instalar',
                  principal: true,
                  alTocar: _instalarPwa,
                ),
                if (_apk) ...[
                  const SizedBox(height: Espacio.s2),
                  _Opcion(
                    icono: Icons.android_rounded,
                    titulo: 'Descargar el instalador (APK)',
                    detalle:
                        'Para maestros: incluye cámara con sello de ubicación y trabajo sin señal. '
                        'Android te pedirá permitir instalar desde Chrome.',
                    accion: 'Descargar APK',
                    alTocar: _bajarApk,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.accion,
    required this.alTocar,
    this.principal = false,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final String accion;
  final VoidCallback alTocar;
  final bool principal;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    return Container(
      padding: const EdgeInsets.all(Espacio.s2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radios.ficha),
        border: Border.all(color: c.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: c.tinta),
              const SizedBox(width: Espacio.s1),
              Expanded(child: Text(titulo, style: t.titleMedium)),
            ],
          ),
          const SizedBox(height: Espacio.s1),
          Text(detalle, style: t.bodySmall),
          const SizedBox(height: Espacio.s2),
          SizedBox(
            width: double.infinity,
            child: principal
                ? FilledButton(onPressed: alTocar, child: Text(accion))
                : OutlinedButton(onPressed: alTocar, child: Text(accion)),
          ),
        ],
      ),
    );
  }
}

/// Instrucciones cuando el navegador no ofrece diálogo propio (Safari, Firefox).
class _Pasos extends StatelessWidget {
  const _Pasos({required this.ios});

  final bool ios;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final pasos = ios
        ? const [
            (Icons.ios_share_rounded, 'Toca Compartir en la barra de Safari.'),
            (
              Icons.add_box_outlined,
              'Desliza y elige "Agregar a pantalla de inicio".',
            ),
            (
              Icons.check_rounded,
              'Toca "Agregar". Talachas queda junto a tus apps.',
            ),
          ]
        : const [
            (Icons.more_vert_rounded, 'Abre el menú del navegador (⋮).'),
            (
              Icons.install_mobile_rounded,
              'Elige "Instalar app" o "Agregar a pantalla principal".',
            ),
            (Icons.check_rounded, 'Confirma. Talachas queda junto a tus apps.'),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (icono, texto)) in pasos.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: Espacio.s2),
            decoration: BoxDecoration(
              border: i == 0 ? null : Border(top: BorderSide(color: c.borde)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: Espacio.s4,
                  child: Text(
                    '${i + 1}',
                    style: t.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(child: Text(texto, style: t.bodyLarge)),
                const SizedBox(width: Espacio.s2),
                Icon(icono, color: c.tintaSuave),
              ],
            ),
          ),
        if (ios) ...[
          const SizedBox(height: Espacio.s1),
          Text(
            '¿Usas Chrome en el iPhone? Abre esta página en Safari: solo Safari puede instalarla.',
            style: t.bodySmall,
          ),
        ],
        const SizedBox(height: Espacio.s3),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Escritorio
// -----------------------------------------------------------------------------

class _DialogoEscritorio extends StatefulWidget {
  const _DialogoEscritorio();

  @override
  State<_DialogoEscritorio> createState() => _DialogoEscritorioState();
}

class _DialogoEscritorioState extends State<_DialogoEscritorio> {
  final _puente = sl<PuenteWeb>();

  @override
  void initState() {
    super.initState();
    _puente.escucharInstalacion(() => mounted ? setState(() {}) : null);
  }

  Future<void> _instalarAqui() async {
    final aceptada = await _puente.instalarApp();
    if (!mounted) return;
    Navigator.pop(context);
    if (aceptada)
      Avisos.mostrar(
        context,
        'Talachas quedó instalada en esta computadora.',
        tipo: TipoAviso.exito,
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colores;
    final enlace = '${Env.publicBaseUrl}/descargar';
    final puedeInstalar =
        _puente.estadoInstalacion == EstadoInstalacion.disponible;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(Espacio.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      'Llévala en tu teléfono',
                      style: t.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: Espacio.s3),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: 'Código QR que abre $enlace',
                    image: true,
                    child: Container(
                      padding: const EdgeInsets.all(Espacio.s1),
                      decoration: BoxDecoration(
                        // El QR siempre en blanco y negro: los lectores fallan con colores invertidos.
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(Radios.control),
                        border: Border.all(color: c.borde),
                      ),
                      child: QrImageView(
                        data: enlace,
                        size: 168,
                        padding: EdgeInsets.zero,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Color(0xFF0F172A),
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Espacio.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Escanéalo con la cámara de tu teléfono.',
                          style: t.titleMedium,
                        ),
                        const SizedBox(height: Espacio.s1),
                        Text(
                          'Se abre esta misma página con la opción de instalar para Android o iPhone.',
                          style: t.bodyMedium?.copyWith(color: c.tintaSuave),
                        ),
                        const SizedBox(height: Espacio.s2),
                        SelectableText(
                          enlace.replaceFirst('https://', ''),
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Espacio.s3),
              const Divider(),
              const SizedBox(height: Espacio.s3),
              Text('O úsala en esta computadora', style: t.titleMedium),
              const SizedBox(height: Espacio.s1),
              Text(
                puedeInstalar
                    ? 'Se abre en su propia ventana y el directorio carga aunque se caiga el internet.'
                    : 'Tu navegador no permite instalarla. En Chrome o Edge aparece el botón para hacerlo.',
                style: t.bodyMedium?.copyWith(color: c.tintaSuave),
              ),
              if (puedeInstalar) ...[
                const SizedBox(height: Espacio.s2),
                FilledButton.icon(
                  onPressed: _instalarAqui,
                  icon: const Icon(Icons.install_desktop_rounded, size: 20),
                  label: const Text('Instalar en esta computadora'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
