/// Datos de la institución y de contacto que muestran Configuración y Ayuda.
/// Un solo lugar para corregirlos.
class AppInfo {
  AppInfo._();

  static const nombreApp = 'GeoPark';
  static const institucion =
      'Institución Universitaria Tecnológica de Santander';
  static const siglas = 'UTS';
  static const sede = 'Campus Bucaramanga';

  /// Dónde queda el parqueadero (se muestra en Inicio). POR CONFIRMAR con
  /// el equipo: venía así de la app original.
  static const lugarParqueadero = 'Edificio F - AkROS';
  static const descripcion =
      'Reserva de espacios en el parqueadero de motocicletas, con cálculo '
      'del tiempo de llegada según tu ubicación y el tráfico.';

  /// Correo y teléfono de soporte de GeoPark. Vacíos = no se muestran.
  ///
  /// PROVISIONAL: este correo aún no existe; el equipo definirá el canal real
  /// (p. ej. un Gmail de GeoPark o un buzón institucional) y se cambia aquí.
  static const correoSoporte = 'soporte.geopark@uts.edu.co';
  static const telefonoSoporte = '';

  static bool get hayCorreoSoporte => correoSoporte.isNotEmpty;
  static bool get hayTelefonoSoporte => telefonoSoporte.isNotEmpty;
}
