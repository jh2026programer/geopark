/// Cuentas de prueba que existen solo en el emulador local de Firebase Auth
/// (las crea `tool/sembrar_emuladores.mjs`). No son cuentas reales.
class CuentaPrueba {
  CuentaPrueba._();

  /// `--dart-define=CUENTA=admin` entra como admin; si no, como usuario.
  static const _cuenta = String.fromEnvironment('CUENTA');

  static const correo = _cuenta == 'admin'
      ? 'admin.emulador@uts.edu.co'
      : 'prueba.emulador@uts.edu.co';
  static const clave = 'emulador-local-123';
}
