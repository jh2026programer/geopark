/// Datos de la institución y de contacto que muestran Configuración y Ayuda.
/// Un solo lugar para corregirlos.
class AppInfo {
  AppInfo._();

  static const nombreApp = 'GeoPark';
  static const institucion =
      'Institución Universitaria Tecnológica de Santander';
  static const siglas = 'UTS';
  static const sede = 'Campus Bucaramanga';
  static const descripcion =
      'Reserva de espacios en el parqueadero de motocicletas, con cálculo '
      'del tiempo de llegada según tu ubicación y el tráfico.';

  /// Correo y teléfono de soporte de GeoPark. Vacíos = no se muestran (hasta
  /// que el equipo defina un canal real; no se publican datos inventados).
  static const correoSoporte = '';
  static const telefonoSoporte = '';

  static bool get hayCorreoSoporte => correoSoporte.isNotEmpty;
  static bool get hayTelefonoSoporte => telefonoSoporte.isNotEmpty;
}
