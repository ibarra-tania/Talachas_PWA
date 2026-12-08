import 'package:talachas/features/trabajos/domain/entities/foto_evidencia.dart';
import 'package:talachas/features/trabajos/domain/entities/geo_sello.dart';
import 'package:talachas/features/trabajos/domain/entities/trabajo.dart';

/// Id de trabajo válido (UUID v4) reutilizado en las pruebas.
const trabajoId = 'aaaaaaaa-0000-4000-8000-000000000001';

/// Sello GPS de prueba.
GeoSello sello({double precision = 8}) => GeoSello(
      latitud: 19.4326,
      longitud: -99.1332,
      precisionM: precision,
      capturadoEn: DateTime.utc(2026, 11, 2, 12),
    );

/// Foto de prueba.
FotoEvidencia foto({
  String id = 'f-1',
  String trabajo = trabajoId,
  EtapaFoto etapa = EtapaFoto.despues,
  int tamano = 300000,
  double precision = 8,
  bool subida = false,
}) =>
    FotoEvidencia(
      id: id,
      trabajoId: trabajo,
      etapa: etapa,
      rutaLocal: '/sandbox/evidencias/$id.jpg',
      sha256: 'a' * 64,
      phashHex: '0f0f0f0f0f0f0f0f',
      tamanoBytes: tamano,
      sello: sello(precision: precision),
      subida: subida,
    );

/// Trabajo de prueba.
Trabajo trabajo({String id = trabajoId, String titulo = 'Cambio de tinaco', List<FotoEvidencia>? fotos}) => Trabajo(
      id: id,
      titulo: titulo,
      oficio: 'plomero',
      colonia: 'Centro',
      sello: sello(),
      fotos: fotos ?? [foto(id: 'f-antes', etapa: EtapaFoto.antes), foto()],
    );
