/// Qué hizo el super_admin (sobre un espacio, una cuenta o la configuración).
enum AccionAuditoria {
  /// Forzó el estado de un espacio (p. ej. liberar uno bloqueado por error).
  forzarEstado('forzar_estado', 'Estado forzado'),
  crearEspacio('crear_espacio', 'Espacio creado'),

  /// Ya no se usa (los espacios se inhabilitan); se conserva para leer
  /// registros viejos.
  eliminarEspacio('eliminar_espacio', 'Espacio eliminado'),
  inhabilitarEspacio('inhabilitar_espacio', 'Espacio fuera de servicio'),
  habilitarEspacio('habilitar_espacio', 'Espacio habilitado'),
  suspenderCuenta('suspender_cuenta', 'Cuenta suspendida'),
  revocarSuspension('revocar_suspension', 'Suspensión revocada'),
  cambiarDuracion('cambiar_duracion', 'Duración de reserva'),
  cambiarHorario('cambiar_horario', 'Horario del parqueadero');

  const AccionAuditoria(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;

  static AccionAuditoria fromValor(Object? valor) {
    for (final accion in AccionAuditoria.values) {
      if (accion.valor == valor) return accion;
    }
    return AccionAuditoria.forzarEstado;
  }
}

/// Registro de `historialAuditoria/{logId}`. Solo se agregan; nunca se
/// modifican ni borran (reglas de seguridad).
class RegistroAuditoria {
  const RegistroAuditoria({
    required this.id,
    required this.accion,
    required this.espacioId,
    required this.usuarioId,
    required this.superAdminId,
    required this.motivo,
    required this.fecha,
    this.estadoAnterior,
    this.estadoNuevo,
    this.reservaId,
  });

  final String id;
  final AccionAuditoria accion;

  /// Vacío si la acción no es sobre un espacio.
  final String espacioId;

  /// Cuenta afectada (suspensiones); vacío si no aplica.
  final String usuarioId;
  final String superAdminId;
  final String motivo;
  final DateTime fecha;

  /// Valor numérico de `EstadoEspacio` (`null` si no aplica, p. ej. al crear).
  final int? estadoAnterior;
  final int? estadoNuevo;

  /// Reserva afectada por un override, si había una.
  final String? reservaId;

  factory RegistroAuditoria.fromMap(String id, Map<dynamic, dynamic> map) {
    final timestamp = map['timestamp'];
    return RegistroAuditoria(
      id: id,
      accion: AccionAuditoria.fromValor(map['accion']),
      espacioId: map['espacioId']?.toString() ?? '',
      usuarioId: map['usuarioId']?.toString() ?? '',
      superAdminId: map['superAdminId']?.toString() ?? '',
      motivo: map['motivo']?.toString() ?? '',
      fecha: timestamp is num
          ? DateTime.fromMillisecondsSinceEpoch(timestamp.toInt())
          : DateTime.fromMillisecondsSinceEpoch(0),
      estadoAnterior: map['estadoAnterior'] is num
          ? (map['estadoAnterior'] as num).toInt()
          : null,
      estadoNuevo: map['estadoNuevo'] is num
          ? (map['estadoNuevo'] as num).toInt()
          : null,
      reservaId: map['reservaId']?.toString(),
    );
  }
}
