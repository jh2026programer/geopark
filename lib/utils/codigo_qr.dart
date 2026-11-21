/// Formato del código QR de una reserva:
///
/// `GEOPARK|ENTRADA|RES:<reservaId>|ESP:<espacioId>|HORA:<HH:mm>|UID:<uid>`
///
/// (Los QR anteriores traían además `SEC:<sección>`; al leer se ignora.)
///
/// El QR es texto plano, sin firma: solo sirve para **identificar** la
/// reserva (`RES`). Los demás campos son informativos; quien lo escanea debe
/// usar los datos de la reserva guardada en la base de datos, nunca los del QR.
class CodigoQrReserva {
  const CodigoQrReserva({
    required this.reservaId,
    this.espacioId,
    this.usuarioId,
  });

  static const prefijo = 'GEOPARK';

  /// Prefijo de los QR generados antes del cambio de nombre del proyecto. Se
  /// sigue aceptando al leer (un QR solo vale 10 min para entrar, pero una
  /// reserva `en_curso` puede usar un QR viejo para salir).
  static const _prefijoAnterior = 'PARKING-UTS';

  final String reservaId;
  final String? espacioId;
  final String? usuarioId;

  static String generar({
    required String reservaId,
    required String espacioId,
    required String horaInicio,
    required String usuarioId,
  }) {
    return '$prefijo|ENTRADA|'
        'RES:$reservaId|'
        'ESP:$espacioId|'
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
      espacioId: datos['ESP'],
      usuarioId: datos['UID'],
    );
  }

  /// `true` si el espacio y el usuario del QR (cuando los trae) son los de la
  /// reserva guardada. Si no coinciden, el código fue alterado.
  bool coincideCon({required String espacioId, required String usuarioId}) =>
      (this.espacioId == null || this.espacioId == espacioId) &&
      (this.usuarioId == null || this.usuarioId == usuarioId);
}
