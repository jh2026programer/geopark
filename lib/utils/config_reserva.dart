/// Parámetros de la reserva, iguales para todos los usuarios.
class ConfigReserva {
  ConfigReserva._();

  /// Plazo para llegar y validar el ingreso con el QR. **Para cambiarlo
  /// (p. ej. a 12 o 15 minutos) basta con editar este valor.**
  ///
  /// Máximo 30 minutos: las reglas de seguridad (`database.rules.json`)
  /// rechazan plazos mayores. Si alguna vez se necesita más, subir también
  /// ese límite en las reglas.
  static const duracion = Duration(minutes: 10);
}
