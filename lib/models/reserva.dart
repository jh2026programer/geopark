/// Estado de una reserva. [valor] es el string guardado en
/// `reservas/{id}/estado`.
enum EstadoReserva {
  activa('activa'),
  enCurso('en_curso'),
  completada('completada'),
  /// Cancelada por el propio usuario.
  cancelada('cancelada'),

  /// Cancelada por un admin/super_admin desde el panel.
  canceladaAdmin('cancelada_admin'),
  expirada('expirada');

  const EstadoReserva(this.valor);

  final String valor;

  /// Cualquiera de las dos cancelaciones.
  bool get esCancelacion =>
      this == EstadoReserva.cancelada || this == EstadoReserva.canceladaAdmin;

  /// Lanza [FormatException] si el valor no corresponde a ningún estado.
  static EstadoReserva fromValor(Object? valor) {
    for (final estado in EstadoReserva.values) {
      if (estado.valor == valor) return estado;
    }
    throw FormatException('Estado de reserva desconocido: $valor');
  }
}

/// Reserva de un espacio, tal como se guarda en `reservas/{numeroReserva}`.
class Reserva {
  const Reserva({
    required this.numeroReserva,
    required this.usuarioId,
    required this.espacio,
    required this.seccion,
    required this.estado,
    required this.fecha,
    required this.horaInicio,
    required this.fechaReserva,
    required this.fechaExpiracion,
    this.horaEntrada,
    this.horaSalida,
    this.tiempoTotal,
  });

  /// Formato `RES-<millisecondsSinceEpoch>`. También es la clave del nodo.
  final String numeroReserva;
  final String usuarioId;

  /// Número del espacio. En Firebase se guarda como String.
  final int espacio;

  /// "Sección A" / "Sección B".
  final String seccion;
  final EstadoReserva estado;

  /// Texto `d/m/yyyy`. Se actualiza al registrar entrada y salida.
  final String fecha;

  /// Texto `HH:mm` del momento en que se creó la reserva.
  final String horaInicio;
  final DateTime fechaReserva;

  /// Límite (UTC) para validar el ingreso con el QR. Se guarda dos veces:
  /// `fechaExpiracion` (texto ISO, formato histórico) y `expiraEn`
  /// (milisegundos desde epoch; es el que pueden comparar las reglas de
  /// seguridad con `now`).
  final DateTime fechaExpiracion;
  final DateTime? horaEntrada;
  final DateTime? horaSalida;

  /// Texto `"<h>h <m>min"` que se calcula al registrar la salida.
  final String? tiempoTotal;

  String get id => numeroReserva;

  /// `activa` o `en_curso`.
  bool get estaVigente =>
      estado == EstadoReserva.activa || estado == EstadoReserva.enCurso;

  /// Sigue `activa` pero ya pasó su límite para validar el ingreso.
  bool vencidaEn(DateTime ahora) =>
      estado == EstadoReserva.activa && ahora.isAfter(fechaExpiracion);

  /// Lanza [FormatException] si faltan campos obligatorios o no son válidos.
  factory Reserva.fromMap(String id, Map<dynamic, dynamic> map) {
    final espacio = int.tryParse(map['espacio']?.toString() ?? '');
    if (espacio == null) {
      throw FormatException('Reserva $id: espacio inválido (${map['espacio']})');
    }
    return Reserva(
      numeroReserva: map['numeroReserva']?.toString() ?? id,
      usuarioId: map['usuarioId']?.toString() ?? '',
      espacio: espacio,
      seccion: map['seccion']?.toString() ?? '',
      estado: EstadoReserva.fromValor(map['estado']),
      fecha: map['fecha']?.toString() ?? '',
      horaInicio: map['horaInicio']?.toString() ?? '',
      fechaReserva: _parseFechaRequerida(id, 'fechaReserva', map),
      // Las reservas anteriores a `expiraEn` solo tienen el texto ISO.
      fechaExpiracion:
          _desdeMilisegundos(map['expiraEn']) ??
          _parseFechaRequerida(id, 'fechaExpiracion', map),
      horaEntrada: _parseFecha(map['horaEntrada']),
      horaSalida: _parseFecha(map['horaSalida']),
      tiempoTotal: map['tiempoTotal']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'numeroReserva': numeroReserva,
      'usuarioId': usuarioId,
      'espacio': espacio.toString(),
      'seccion': seccion,
      'estado': estado.valor,
      'fecha': fecha,
      'horaInicio': horaInicio,
      'fechaReserva': fechaReserva.toIso8601String(),
      'fechaExpiracion': fechaExpiracion.toIso8601String(),
      'expiraEn': fechaExpiracion.millisecondsSinceEpoch,
      'horaEntrada': horaEntrada?.toIso8601String(),
      'horaSalida': horaSalida?.toIso8601String(),
      'tiempoTotal': tiempoTotal,
    };
  }

  static DateTime? _parseFecha(Object? valor) =>
      valor == null ? null : DateTime.tryParse(valor.toString());

  static DateTime? _desdeMilisegundos(Object? valor) => valor is num
      ? DateTime.fromMillisecondsSinceEpoch(valor.toInt(), isUtc: true)
      : null;

  static DateTime _parseFechaRequerida(
    String id,
    String campo,
    Map<dynamic, dynamic> map,
  ) {
    final fecha = _parseFecha(map[campo]);
    if (fecha == null) {
      throw FormatException('Reserva $id: $campo inválido (${map[campo]})');
    }
    return fecha;
  }
}
