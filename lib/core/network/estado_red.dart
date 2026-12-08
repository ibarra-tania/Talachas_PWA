/// Estado de conectividad efectiva (no solo de la interfaz de red).
enum EstadoRed {
  /// Hay interfaz y el backend respondió.
  enLinea,

  /// Sin interfaz o el backend no responde (Wi-Fi sin internet, obra sin señal).
  sinConexion,
}
