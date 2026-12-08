import 'failures.dart';

/// Resultado explícito de una operación que puede fallar.
///
/// Sustituye a las excepciones en los contratos de `domain`, obligando al
/// llamante a manejar ambos caminos con `switch` exhaustivo:
///
/// ```dart
/// switch (await registrar(trabajo)) {
///   case Ok(:final value): mostrar(value);
///   case Err(:final failure): avisar(failure.mensaje);
/// }
/// ```
sealed class Result<T> {
  const Result();

  /// Atajo para mapear el valor exitoso conservando el fallo.
  Result<R> map<R>(R Function(T value) f) => switch (this) {
        Ok(:final value) => Ok(f(value)),
        Err(:final failure) => Err(failure),
      };

  /// `true` si la operación fue exitosa.
  bool get isOk => this is Ok<T>;
}

/// Éxito con un [value].
final class Ok<T> extends Result<T> {
  /// Envuelve un valor exitoso.
  const Ok(this.value);

  /// Valor producido.
  final T value;
}

/// Fallo tipado.
final class Err<T> extends Result<T> {
  /// Envuelve un [Failure].
  const Err(this.failure);

  /// Causa del error.
  final Failure failure;
}
