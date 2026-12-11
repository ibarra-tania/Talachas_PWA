import 'package:flutter_test/flutter_test.dart';
import 'package:talachas/features/cuenta/domain/direccion.dart';

void main() {
  const casa = Direccion(
    etiqueta: ' Casa ',
    calle: 'Av. Universidad',
    numeroExterior: '1200',
    numeroInterior: '4',
    colonia: 'Xoco',
    codigoPostal: '03330',
    municipio: 'Benito Juárez',
    estado: 'CDMX',
    referencias: '  ',
  );

  test('líneas legibles', () {
    expect(casa.lineaCalle, 'Av. Universidad 1200, int. 4');
    expect(casa.lineaZona, 'Xoco, 03330 Benito Juárez, CDMX');
  });

  test('toJson limpia espacios y manda null en opcionales vacíos', () {
    final j = casa.toJson();
    expect(j['etiqueta'], 'Casa');
    expect(j['referencias'], isNull);
    expect(j['fuente'], 'manual');
    expect(
      j.containsKey('predeterminada'),
      isFalse,
      reason: 'solo cambia con el RPC atómico',
    );
    expect(
      j.containsKey('usuario_id'),
      isFalse,
      reason: 'lo pone el servidor con auth.uid()',
    );
  });

  test('fromJson ida y vuelta', () {
    final fila = {
      'id': 'x',
      ...casa.toJson(),
      'predeterminada': true,
      'latitud': 19.37,
      'longitud': -99.16,
    };
    final d = Direccion.fromJson(fila);
    expect(d.id, 'x');
    expect(d.predeterminada, isTrue);
    expect(d.latitud, 19.37);
    expect(d.fuente, FuenteDireccion.manual);
  });
}
