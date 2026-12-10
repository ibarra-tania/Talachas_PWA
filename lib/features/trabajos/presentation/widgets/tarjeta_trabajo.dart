import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/catalogos.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/ui/componentes.dart';
import '../../../../core/ui/sello.dart';
import '../../domain/entities/foto_evidencia.dart';
import '../../domain/entities/fuente_foto.dart';
import '../../domain/entities/trabajo.dart';
import '../../domain/repositories/trabajo_repository.dart';
import 'estado_visual.dart';
import 'foto_trabajo.dart';

/// Foto de portada: la del "después" (muestra el resultado) o la última.
FotoEvidencia? portadaDe(Trabajo t) {
  if (t.fotos.isEmpty) return null;
  return t.fotos.lastWhere(
    (f) => f.etapa == EtapaFoto.despues,
    orElse: () => t.fotos.last,
  );
}

/// Tarjeta de un trabajo: miniatura, datos, estado y avance del recorrido.
/// Al tocarla abre el detalle.
class TarjetaTrabajo extends StatelessWidget {
  /// Crea la tarjeta.
  const TarjetaTrabajo(this.trabajo, {super.key});

  /// Trabajo a mostrar.
  final Trabajo trabajo;

  @override
  Widget build(BuildContext context) {
    final t = trabajo;
    final e = EstadoVisual.de(t, context.colores);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/trabajo/${t.id}'),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox.square(
                      dimension: 76,
                      child: _Miniatura(portadaDe(t)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.titulo,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${oficios[t.oficio] ?? t.oficio}, '
                          '${DateFormat.MMMd('es_MX').add_Hm().format(t.sello.capturadoEn.toLocal())}',
                          style: TextStyle(
                            color: context.colores.tintaSuave,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            PastillaEstado(
                              texto: e.etiqueta,
                              color: e.color,
                              icono: e.icono,
                              compacta: true,
                            ),
                            const Spacer(),
                            Icon(
                              Icons.photo_library_outlined,
                              size: 15,
                              color: context.colores.tintaSuave,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${t.fotos.length}',
                              style: TextStyle(
                                color: context.colores.tintaSuave,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Trabajo confirmado por el cliente: recibe su sello (único en cada trabajo).
                  if (t.estado == EstadoTrabajo.verificado)
                    Sello(tamano: 60, semilla: t.id)
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      color: context.colores.tintaSuave,
                    ),
                ],
              ),
            ),
            // Avance del recorrido (4 tramos): de un vistazo, cuánto falta.
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: EdgeInsets.only(right: i < 3 ? 2 : 0),
                      color: i < e.completadas
                          ? e.color
                          : context.colores.borde.withValues(alpha: 0.5),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Miniatura que resuelve su fuente una sola vez (archivo o URL firmada).
class _Miniatura extends StatefulWidget {
  const _Miniatura(this.foto);

  final FotoEvidencia? foto;

  @override
  State<_Miniatura> createState() => _MiniaturaState();
}

class _MiniaturaState extends State<_Miniatura> {
  Future<Map<String, FuenteFoto>>? _fuente;

  @override
  void initState() {
    super.initState();
    _resolver();
  }

  @override
  void didUpdateWidget(_Miniatura old) {
    super.didUpdateWidget(old);
    if (old.foto?.id != widget.foto?.id ||
        old.foto?.subida != widget.foto?.subida)
      _resolver();
  }

  void _resolver() {
    final f = widget.foto;
    _fuente = f == null ? null : sl<TrabajoRepository>().fuentesFotos([f]);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.foto;
    if (f == null) {
      return ColoredBox(
        color: context.colores.superficieAlta,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: context.colores.tintaSuave,
        ),
      );
    }
    return FutureBuilder(
      future: _fuente,
      builder: (_, s) => FotoTrabajo(fuente: s.data?[f.id], anchoCache: 220),
    );
  }
}
