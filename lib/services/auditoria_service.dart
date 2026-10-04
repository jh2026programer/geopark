import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../models/reserva.dart';

/// El espacio está ocupado (hay una moto adentro): no se puede inhabilitar
/// hasta que salga.
class EspacioOcupadoException implements Exception {
  const EspacioOcupadoException(this.codigo);

  final String codigo;

  @override
  String toString() =>
      'El espacio $codigo está ocupado. Podrás inhabilitarlo cuando salga la '
      'moto.';
}

/// Acciones delicadas del `super_admin` sobre los espacios y su historial de
/// auditoría (`historialAuditoria/`). Toda acción pide un motivo y queda
/// registrada: quién, cuándo, qué y por qué.
class AuditoriaService {
  AuditoriaService({FirebaseDatabase? db})
    : _root = (db ?? FirebaseDatabase.instance).ref();

  final DatabaseReference _root;

  /// Quien hace la operación (el super_admin con la sesión abierta).
  String? get _superAdminActual => FirebaseAuth.instance.currentUser?.uid;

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
    return _historial.push().set(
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
        reservaAfectada = await _liberarYTerminarReserva(
          id,
          espacio.reservaId,
          cambios,
        );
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

  /// Agrega a [cambios] las rutas que dejan el espacio libre y, si tenía una
  /// reserva activa o en curso, la terminan como `cancelada_admin` y liberan
  /// la reserva vigente de esa cuenta. Devuelve la reserva afectada.
  Future<String?> _liberarYTerminarReserva(
    String espacioId,
    String? reservaId,
    Map<String, Object?> cambios,
  ) async {
    cambios.addAll({
      'espacios/$espacioId/estado': EstadoEspacio.disponible.valor,
      'espacios/$espacioId/usuarioId': null,
      'espacios/$espacioId/reservaId': null,
      'espacios/$espacioId/expiraEn': null,
      'espacios/$espacioId/horaEntrada': null,
    });
    if (reservaId == null) return null;

    final datos = (await _root.child('reservas/$reservaId').get()).value;
    if (datos is! Map) return null;
    final estado = datos['estado'];
    if (estado == EstadoReserva.activa.valor ||
        estado == EstadoReserva.enCurso.valor) {
      cambios['reservas/$reservaId/estado'] =
          EstadoReserva.canceladaAdmin.valor;
      cambios['reservas/$reservaId/canceladaPor'] = _superAdminActual;
      cambios['reservas/$reservaId/finalizadaEn'] = ServerValue.timestamp;
    }
    // Libera la reserva vigente de la cuenta solo si apunta a esta.
    final uid = datos['usuarioId']?.toString();
    if (uid != null && uid.isNotEmpty) {
      final vigente = await _root.child('reservasVigentes/$uid').get();
      if (vigente.value?.toString() == reservaId) {
        cambios['reservasVigentes/$uid'] = null;
      }
    }
    return reservaId;
  }

  /// Pone el espacio fuera de servicio (sin motivo; queda auditado con quién
  /// y cuándo). Si estaba **reservado**, la reserva se cancela
  /// (`cancelada_admin`) y el usuario recibe la notificación. Si está
  /// **ocupado**, lanza [EspacioOcupadoException]: se inhabilita cuando salga
  /// la moto. Lee el estado actual del servidor antes de decidir.
  Future<void> inhabilitar({
    required String espacioId,
    required String superAdminId,
  }) async {
    final valor = (await _root.child('espacios/$espacioId').get()).value;
    if (valor is! Map) return;
    final espacio = Espacio.fromMap(espacioId, valor);
    if (espacio.fueraDeServicio) return;
    if (espacio.estado == EstadoEspacio.ocupado) {
      throw EspacioOcupadoException(espacio.codigo);
    }

    final cambios = <String, Object?>{
      'espacios/$espacioId/fueraDeServicio': true,
    };
    String? reservaAfectada;
    if (espacio.estado == EstadoEspacio.reservado) {
      reservaAfectada = await _liberarYTerminarReserva(
        espacioId,
        espacio.reservaId,
        cambios,
      );
    }
    final logId = _historial.push().key!;
    cambios['historialAuditoria/$logId'] = _registro(
      accion: AccionAuditoria.inhabilitarEspacio,
      espacioId: espacioId,
      superAdminId: superAdminId,
      motivo: reservaAfectada == null
          ? 'Espacio fuera de servicio'
          : 'Espacio fuera de servicio (se canceló su reserva)',
      estadoAnterior: espacio.estado.valor,
      reservaId: reservaAfectada,
    );
    await _root.update(cambios);
  }

  /// Vuelve a poner el espacio en servicio.
  Future<void> habilitar({
    required String espacioId,
    required String superAdminId,
  }) {
    final logId = _historial.push().key!;
    return _root.update({
      'espacios/$espacioId/fueraDeServicio': null,
      'historialAuditoria/$logId': _registro(
        accion: AccionAuditoria.habilitarEspacio,
        espacioId: espacioId,
        superAdminId: superAdminId,
        motivo: 'Espacio habilitado de nuevo',
      ),
    });
  }
}
