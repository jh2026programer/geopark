/// Estado de un espacio. [valor] es el entero guardado en
/// `espacios/{espacioId}/estado`.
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

/// Espacio de parqueo, tal como se guarda en `espacios/{espacioId}`.
///
/// El edificio tiene sótanos numerados desde 1 y, dentro de cada sótano,
/// espacios numerados desde 1. La clave del nodo es también el código que ve
/// el usuario: `S<sótano>-<número con 3 dígitos>`, p. ej. `S1-007`.
class Espacio {
  const Espacio({
    required this.id,
    required this.sotano,
    required this.numero,
    this.estado = EstadoEspacio.disponible,
    this.usuarioId,
    this.reservaId,
    this.horaEntrada,
    this.expiraEn,
    this.fueraDeServicio = false,
  });

  /// Clave del nodo en `espacios/` (p. ej. `S1-007`).
  final String id;
  final int sotano;

  /// Número dentro del sótano.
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

  /// Inhabilitado por el super_admin (p. ej. dañado): se sigue viendo, pero
  /// nadie lo puede reservar y no cuenta en la capacidad. Es independiente
  /// de [estado].
  final bool fueraDeServicio;

  /// Se puede reservar: disponible y en servicio.
  bool get reservable => estado == EstadoEspacio.disponible && !fueraDeServicio;

  /// Código del espacio para [sotano] y [numero]: `S1-007`.
  static String idPara(int sotano, int numero) =>
      'S$sotano-${numero.toString().padLeft(3, '0')}';

  /// Código visible. Coincide con [id] salvo en espacios del formato viejo
  /// (claves `"1"`…`"24"`).
  String get codigo => idPara(sotano, numero);

  /// Reservado con el límite de ingreso ya pasado.
  bool reservaVencidaEn(DateTime ahora) =>
      estado == EstadoEspacio.reservado &&
      expiraEn != null &&
      ahora.isAfter(expiraEn!);

  factory Espacio.fromMap(String id, Map<dynamic, dynamic> map) {
    final horaEntrada = map['horaEntrada'];
    final expiraEn = map['expiraEn'];
    return Espacio(
      id: id,
      // Los espacios del formato viejo (claves "1"…"24") no tienen sótano ni
      // número: se tratan como sótano 1 con el número de la clave.
      sotano: _entero(map['sotano']) ?? 1,
      numero: _entero(map['numero']) ?? int.tryParse(id) ?? 0,
      estado: EstadoEspacio.fromValor(map['estado']),
      usuarioId: map['usuarioId']?.toString(),
      reservaId: map['reservaId']?.toString(),
      horaEntrada: horaEntrada == null
          ? null
          : DateTime.tryParse(horaEntrada.toString()),
      expiraEn: expiraEn is num
          ? DateTime.fromMillisecondsSinceEpoch(expiraEn.toInt(), isUtc: true)
          : null,
      fueraDeServicio: map['fueraDeServicio'] == true,
    );
  }

  /// Convierte el valor completo del nodo `espacios`, ordenado por sótano y
  /// número.
  ///
  /// Con el formato viejo (claves numéricas consecutivas) Firebase puede
  /// devolverlo como `List` (con `null` en la posición 0); se acepta también.
  static List<Espacio> listFromSnapshotValue(Object? valor) {
    final espacios = <Espacio>[];
    if (valor is List) {
      for (var i = 0; i < valor.length; i++) {
        final item = valor[i];
        if (item is Map) espacios.add(Espacio.fromMap(i.toString(), item));
      }
    } else if (valor is Map) {
      valor.forEach((clave, item) {
        if (item is Map) espacios.add(Espacio.fromMap(clave.toString(), item));
      });
    }
    espacios.sort((a, b) {
      final porSotano = a.sotano.compareTo(b.sotano);
      return porSotano != 0 ? porSotano : a.numero.compareTo(b.numero);
    });
    return espacios;
  }

  /// Incluye los campos nulos para que un `set()` los borre en Firebase.
  Map<String, dynamic> toMap() {
    return {
      'sotano': sotano,
      'numero': numero,
      'estado': estado.valor,
      'usuarioId': usuarioId,
      'reservaId': reservaId,
      'horaEntrada': horaEntrada?.toIso8601String(),
      'expiraEn': expiraEn?.millisecondsSinceEpoch,
      // Solo se guarda cuando está fuera de servicio.
      'fueraDeServicio': fueraDeServicio ? true : null,
    };
  }

  static int? _entero(Object? valor) => switch (valor) {
    int v => v,
    num v => v.toInt(),
    String v => int.tryParse(v),
    _ => null,
  };
}
