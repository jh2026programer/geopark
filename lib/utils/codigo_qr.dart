/// Formato del código QR de una reserva:
///
/// `GEOPARK|ENTRADA|RES:<reservaId>|ESP:<espacio>|SEC:<seccion>|HORA:<HH:mm>|UID:<uid>`
///
/// El QR es texto plano, sin firma: solo sirve para **identificar** la
/// reserva (`RES`). Los demás campos son informativos; quien lo escanea debe
/// usar los datos de la reserva guardada en la base de datos, nunca los del QR.
class CodigoQrReserva {
  const CodigoQrReserva({
    required this.reservaId,
    this.espacio,
    this.seccion,
    this.usuarioId,
  });

  static const prefijo = 'GEOPARK';

  /// Prefijo de los QR generados antes del cambio de nombre del proyecto. Se
  /// sigue aceptando al leer (un QR solo vale 10 min para entrar, pero una
  /// reserva `en_curso` puede usar un QR viejo para salir).
  static const _prefijoAnterior = 'PARKING-UTS';

  final String reservaId;
  final String? espacio;
  final String? seccion;
  final String? usuarioId;

  static String generar({
    required String reservaId,
    required String espacio,
    required String seccion,
    required String horaInicio,
    required String usuarioId,
  }) {
    return '$prefijo|ENTRADA|'
        'RES:$reservaId|'
        'ESP:$espacio|'
        'SEC:$seccion|'
        'HORA:$horaInicio|'
        'UID:$usuarioId';
  }

  /// Devuelve `null` si el texto no es un QR de GeoPark o no trae `RES`.
  static CodigoQrReserva? leer(String valor) {
    final partes = valor.split('|');
    if (partes.first != prefijo && partes.first != _prefijoAnterior) {
      return null;
    }

    final datos = <String, String>{};
    for (var i = 2; i < partes.length; i++) {
      final kv = partes[i].split(':');
      if (kv.length >= 2) datos[kv[0]] = kv.sublist(1).join(':');
    }

    final reservaId = datos['RES'];
    if (reservaId == null || reservaId.isEmpty) return null;

    return CodigoQrReserva(
      reservaId: reservaId,
      espacio: datos['ESP'],
      seccion: datos['SEC'],
      usuarioId: datos['UID'],
    );
  }
}
