/// Estado de un espacio. [valor] es el entero guardado en
/// `espacios/{numero}/estado`.
enum EstadoEspacio {
  disponible(0),
  ocupado(1),
  reservado(2);

  const EstadoEspacio(this.valor);

  final int valor;

  /// Acepta int, num o String (Firebase no siempre devuelve el mismo tipo).
  /// Un valor ausente o desconocido se trata como [EstadoEspacio.disponible],
  /// igual que hacen hoy las pantallas.
  static EstadoEspacio fromValor(Object? valor) {
    final int? n = switch (valor) {
      int v => v,
      num v => v.toInt(),
      String v => int.tryParse(v),
      _ => null,
    };
    for (final estado in EstadoEspacio.values) {
      if (estado.valor == n) return estado;
    }
    return EstadoEspacio.disponible;
  }
}

/// Espacio de parqueo, tal como se guarda en `espacios/{numero}`.
///
/// La sección ("Sección A"/"Sección B") no se guarda en Firebase; la UI la
/// deriva del número.
class Espacio {
  const Espacio({
    required this.numero,
    this.estado = EstadoEspacio.disponible,
    this.usuarioId,
    this.reservaId,
    this.horaEntrada,
    this.expiraEn,
  });

  /// Número del espacio; es la clave del nodo (`"1"`, `"2"`, ...).
  final int numero;
  final EstadoEspacio estado;
  final String? usuarioId;
  final String? reservaId;
  final DateTime? horaEntrada;

  /// Mientras está `reservado`: el límite de la reserva para validar el
  /// ingreso (copia de `Reserva.fechaExpiracion`). Está en el espacio porque
  /// `espacios/` lo puede leer cualquiera; así cualquier cliente detecta una
  /// reserva vencida sin leer las reservas ajenas. Se guarda en milisegundos.
  final DateTime? expiraEn;

  String get id => numero.toString();

  /// Reservado con el límite de ingreso ya pasado.
  bool reservaVencidaEn(DateTime ahora) =>
      estado == EstadoEspacio.reservado &&
      expiraEn != null &&
      ahora.isAfter(expiraEn!);

  factory Espacio.fromMap(int numero, Map<dynamic, dynamic> map) {
    final horaEntrada = map['horaEntrada'];
    final expiraEn = map['expiraEn'];
    return Espacio(
      numero: numero,
      estado: EstadoEspacio.fromValor(map['estado']),
      usuarioId: map['usuarioId']?.toString(),
      reservaId: map['reservaId']?.toString(),
      horaEntrada: horaEntrada == null
          ? null
          : DateTime.tryParse(horaEntrada.toString()),
      expiraEn: expiraEn is num
          ? DateTime.fromMillisecondsSinceEpoch(expiraEn.toInt(), isUtc: true)
          : null,
    );
  }

  /// Convierte el valor completo del nodo `espacios`.
  ///
  /// Como las claves son números consecutivos, Firebase puede devolverlo como
  /// `List` (con `null` en la posición 0) o como `Map`; se aceptan ambos.
  /// El resultado queda ordenado por número.
  static List<Espacio> listFromSnapshotValue(Object? valor) {
    final espacios = <Espacio>[];
    if (valor is List) {
      for (var i = 0; i < valor.length; i++) {
        final item = valor[i];
        if (item is Map) espacios.add(Espacio.fromMap(i, item));
      }
    } else if (valor is Map) {
      valor.forEach((clave, item) {
        final numero = int.tryParse(clave.toString());
        if (numero != null && item is Map) {
          espacios.add(Espacio.fromMap(numero, item));
        }
      });
    }
    espacios.sort((a, b) => a.numero.compareTo(b.numero));
    return espacios;
  }

  /// Incluye los campos nulos para que un `set()` los borre en Firebase.
  Map<String, dynamic> toMap() {
    return {
      'estado': estado.valor,
      'usuarioId': usuarioId,
      'reservaId': reservaId,
      'horaEntrada': horaEntrada?.toIso8601String(),
      'expiraEn': expiraEn?.millisecondsSinceEpoch,
    };
  }
}
