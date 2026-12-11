import 'package:flutter_test/flutter_test.dart';
import 'package:talachas/core/util/telefono.dart';

void main() {
  group('normalizarTelefono', () {
    test('10 dígitos con espacios, guiones o paréntesis → +52', () {
      expect(normalizarTelefono('55 1234 5678'), '+525512345678');
      expect(normalizarTelefono('(55) 1234-5678'), '+525512345678');
      expect(normalizarTelefono('55.1234.5678'), '+525512345678');
    });

    test(
      'quita prefijos heredados de México (044/045 y el 1 de celulares)',
      () {
        expect(normalizarTelefono('044 55 1234 5678'), '+525512345678');
        expect(normalizarTelefono('+52 1 55 1234 5678'), '+525512345678');
        expect(normalizarTelefono('521 55 1234 5678'), '+525512345678');
      },
    );

    test('acepta 52 sin + y el formato 00 internacional', () {
      expect(normalizarTelefono('52 55 1234 5678'), '+525512345678');
      expect(normalizarTelefono('0052 55 1234 5678'), '+525512345678');
    });

    test('otros países con +', () {
      expect(normalizarTelefono('+1 (415) 555-0132'), '+14155550132');
      expect(normalizarTelefono('+34 612 345 678'), '+34612345678');
    });

    test('rechaza lo que no es un número completo', () {
      expect(normalizarTelefono(''), isNull);
      expect(normalizarTelefono('5512345'), isNull);
      expect(normalizarTelefono('+52 55 1234'), isNull);
      expect(normalizarTelefono('abc'), isNull);
    });
  });

  test('validarTelefono: vacío es válido salvo que sea obligatorio', () {
    expect(validarTelefono(''), isNull);
    expect(validarTelefono('', obligatorio: true), isNotNull);
    expect(validarTelefono('123'), isNotNull);
    expect(validarTelefono('5512345678'), isNull);
  });

  test('formatearTelefono agrupa los números de México', () {
    expect(formatearTelefono('+525512345678'), '+52 55 1234 5678');
    expect(formatearTelefono('+14155550132'), '+14155550132');
  });
}
