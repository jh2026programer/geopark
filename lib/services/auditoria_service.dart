import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../models/reserva.dart';

/// Acciones delicadas del `super_admin` sobre los espacios y su historial de
/// auditoría (`historialAuditoria/`). Toda acción pide un motivo y queda
/// registrada: quién, cuándo, qué y por qué.
class AuditoriaService {
  AuditoriaService({FirebaseDatabase? db})
    : _root = (db ?? FirebaseDatabase.instance).ref();

  final DatabaseReference _root;

  DatabaseReference get _historial => _root.child('historialAuditoria');

  /// Los últimos 200 registros, del más reciente al más antiguo.
  Stream<List<RegistroAuditoria>> escucharHistorial() => _historial
      .orderByChild('timestamp')
      .limitToLast(200)
      .onValue
      .map((evento) {
        final registros = <RegistroAuditoria>[
          for (final hijo in evento.snapshot.children)
            if (hijo.value is Map)
              RegistroAuditoria.fromMap(hijo.key!, hijo.value as Map),
        ];
        registros.sort((a, b) => b.fecha.compareTo(a.fecha));
        return registros;
      });

  Map<String, Object?> _registro({
    required AccionAuditoria accion,
    required String espacioId,
    required String superAdminId,
    required String motivo,
    int? estadoAnterior,
    int? estadoNuevo,
    String? reservaId,
  }) => {
    'accion': accion.valor,
    'espacioId': espacioId,
    'superAdminId': superAdminId,
    'motivo': motivo,
    'estadoAnterior': estadoAnterior,
    'estadoNuevo': estadoNuevo,
    'reservaId': reservaId,
    'timestamp': ServerValue.timestamp,
  };

  /// Registra una acción que ya se hizo (crear o eliminar espacios).
  Future<void> registrar({
    required AccionAuditoria accion,
    required String espacioId,
    required String superAdminId,
    required String motivo,
    int? estadoAnterior,
    int? estadoNuevo,
  }) {
    return _historial
        .push()
        .set(
          _registro(
            accion: accion,
            espacioId: espacioId,
            superAdminId: superAdminId,
            motivo: motivo,
            estadoAnterior: estadoAnterior,
            estadoNuevo: estadoNuevo,
          ),
        );
  }

  /// Override: fuerza el estado de [espacio], en un solo `update()` junto con
  /// su registro de auditoría.
  ///
  /// - A **disponible**: libera el espacio; si tenía una reserva activa o en
  ///   curso, la termina como `cancelada_admin` y libera la reserva vigente
  ///   de esa cuenta.
  /// - A **ocupado**: para una moto que entró sin reserva (solo desde
  ///   disponible).
  Future<void> forzarEstado({
    required Espacio espacio,
    required EstadoEspacio nuevoEstado,
    required String motivo,
    required String superAdminId,
  }) async {
    final id = espacio.id;
    final cambios = <String, Object?>{};
    String? reservaAfectada;

    switch (nuevoEstado) {
      case EstadoEspacio.disponible:
        cambios.addAll({
          'espacios/$id/estado': EstadoEspacio.disponible.valor,
          'espacios/$id/usuarioId': null,
          'espacios/$id/reservaId': null,
          'espacios/$id/expiraEn': null,
          'espacios/$id/horaEntrada': null,
        });
        final reservaId = espacio.reservaId;
        if (reservaId != null) {
          final snapshot = await _root.child('reservas/$reservaId').get();
          final datos = snapshot.value;
          if (datos is Map) {
            reservaAfectada = reservaId;
            final estado = datos['estado'];
            if (estado == EstadoReserva.activa.valor ||
                estado == EstadoReserva.enCurso.valor) {
              cambios['reservas/$reservaId/estado'] =
                  EstadoReserva.canceladaAdmin.valor;
            }
            // Libera la reserva vigente de la cuenta solo si apunta a esta.
            final uid = datos['usuarioId']?.toString();
            if (uid != null && uid.isNotEmpty) {
              final vigente = await _root.child('reservasVigentes/$uid').get();
              if (vigente.value?.toString() == reservaId) {
                cambios['reservasVigentes/$uid'] = null;
              }
            }
          }
        }
      case EstadoEspacio.ocupado:
        cambios.addAll({
          'espacios/$id/estado': EstadoEspacio.ocupado.valor,
          'espacios/$id/usuarioId': null,
          'espacios/$id/reservaId': null,
          'espacios/$id/expiraEn': null,
          'espacios/$id/horaEntrada': DateTime.now().toIso8601String(),
        });
      case EstadoEspacio.reservado:
        throw ArgumentError('Un espacio solo se reserva con una reserva real');
    }

    final logId = _historial.push().key!;
    cambios['historialAuditoria/$logId'] = _registro(
      accion: AccionAuditoria.forzarEstado,
      espacioId: id,
      superAdminId: superAdminId,
      motivo: motivo,
      estadoAnterior: espacio.estado.valor,
      estadoNuevo: nuevoEstado.valor,
      reservaId: reservaAfectada,
    );
    await _root.update(cambios);
  }
}
