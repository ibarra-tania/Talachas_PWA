import 'package:flutter_test/flutter_test.dart';
import 'package:talachas/features/auth/domain/validadores.dart';

void main() {
  test('validarCorreo', () {
    expect(validarCorreo(''), 'Escribe tu correo.');
    expect(validarCorreo('juan'), isNotNull);
    expect(validarCorreo('juan@correo'), isNotNull);
    expect(validarCorreo('  juan@correo.mx '), isNull);
  });

  test('validarContrasenaNueva enumera lo que falta', () {
    expect(validarContrasenaNueva(''), 'Crea una contraseña.');
    expect(
      validarContrasenaNueva('abc'),
      'Falta: 8 caracteres o más, un número.',
    );
    expect(validarContrasenaNueva('12345678'), 'Falta: una letra.');
    expect(validarContrasenaNueva('tinaco2026'), isNull);
    expect(validarContrasenaNueva('añilñ1234'), isNull);
  });

  test('validarNombre sigue el CHECK de la BD (2–80)', () {
    expect(validarNombre(' a '), isNotNull);
    expect(validarNombre('Jo'), isNull);
    expect(validarNombre('x' * 81), isNotNull);
  });

  test('RequisitoContrasena.cumple', () {
    expect(RequisitoContrasena.largo.cumple('1234567'), isFalse);
    expect(RequisitoContrasena.letra.cumple('Ñ'), isTrue);
    expect(RequisitoContrasena.numero.cumple('sin'), isFalse);
  });
}
