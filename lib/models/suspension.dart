/// Duraciones que puede elegir el super_admin al suspender una cuenta.
enum DuracionSuspension {
  unDia('1 día', Duration(days: 1)),
  sieteDias('7 días', Duration(days: 7)),
  treintaDias('30 días', Duration(days: 30)),
  indefinida('Indefinida', null);

  const DuracionSuspension(this.etiqueta, this.duracion);

  final String etiqueta;

  /// `null` = indefinida.
  final Duration? duracion;
}

/// Suspensión de una cuenta de usuario (`suspensiones/{uid}`). Mientras está
/// vigente la persona puede entrar a la app pero no reservar (lo impiden las
/// reglas de seguridad). Solo el super_admin suspende o revoca.
class Suspension {
  const Suspension({
    required this.uid,
    required this.motivo,
    required this.por,
    required this.indefinida,
    this.desde,
    this.hasta,
  });

  final String uid;
  final String motivo;

  /// UID del super_admin que la aplicó.
  final String por;
  final bool indefinida;
  final DateTime? desde;

  /// Fin de la suspensión (`null` si es indefinida).
  final DateTime? hasta;

  bool vigenteEn(DateTime ahora) =>
      indefinida || (hasta != null && ahora.isBefore(hasta!));

  /// "indefinidamente" o "hasta el 2/10 14:30".
  String get textoHasta {
    final fin = hasta;
    if (indefinida || fin == null) return 'indefinidamente';
    final f = fin.toLocal();
    return 'hasta el ${f.day}/${f.month} '
        '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';
  }

  factory Suspension.fromMap(String uid, Map<dynamic, dynamic> map) {
    DateTime? fecha(Object? v) =>
        v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
    return Suspension(
      uid: uid,
      motivo: map['motivo']?.toString() ?? '',
      por: map['por']?.toString() ?? '',
      indefinida: map['indefinida'] == true,
      desde: fecha(map['desde']),
      hasta: fecha(map['hasta']),
    );
  }
}
