import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../models/reserva.dart';
import '../models/suspension.dart';
import 'reloj_servidor.dart';

/// La cuenta está suspendida y no puede reservar.
class CuentaSuspendidaException implements Exception {
  const CuentaSuspendidaException(this.suspension);

  final Suspension suspension;

  @override
  String toString() =>
      'Tu cuenta está suspendida ${suspension.textoHasta}. Motivo: '
      '${suspension.motivo}';
}

/// Suspensiones de cuentas de usuario (`suspensiones/{uid}`). Solo el
/// `super_admin` suspende o revoca (reglas); cada acción queda auditada.
class SuspensionService {
  SuspensionService({FirebaseDatabase? db})
    : _root = (db ?? FirebaseDatabase.instance).ref();

  final DatabaseReference _root;

  DatabaseReference get _suspensiones => _root.child('suspensiones');

  /// Todas las suspensiones (vigentes o ya vencidas), por uid.
  Stream<Map<String, Suspension>> escucharSuspensiones() =>
      _suspensiones.onValue.map((evento) {
        final valor = evento.snapshot.value;
        return {
          if (valor is Map)
            for (final e in valor.entries)
              if (e.value is Map)
                e.key.toString(): Suspension.fromMap(
                  e.key.toString(),
                  e.value as Map,
                ),
        };
      });

  /// La suspensión de [uid] (o `null`), en vivo.
  Stream<Suspension?> escucharSuspensionDe(String uid) =>
      _suspensiones.child(uid).onValue.map((evento) {
        final valor = evento.snapshot.value;
        return valor is Map ? Suspension.fromMap(uid, valor) : null;
      });

  /// Lanza [CuentaSuspendidaException] si [uid] tiene una suspensión vigente.
  Future<void> verificarQuePuedeReservar(String uid) async {
    final valor = (await _suspensiones.child(uid).get()).value;
    if (valor is! Map) return;
    final suspension = Suspension.fromMap(uid, valor);
    if (suspension.vigenteEn(RelojServidor.ahora())) {
      throw CuentaSuspendidaException(suspension);
    }
  }

  /// Suspende la cuenta [uid]. Si tiene una reserva **activa** (aún no
  /// entra), se cancela como `cancelada_admin` y se libera su espacio; si
  /// está **en curso** (la moto está adentro) se le deja salir. Todo en un
  /// solo `update()` junto con su registro de auditoría.
  Future<void> suspender({
    required String uid,
    required DuracionSuspension duracion,
    required String motivo,
    required String superAdminId,
  }) async {
    final ahora = RelojServidor.ahora();
    final cambios = <String, Object?>{
      'suspensiones/$uid': {
        'motivo': motivo,
        'por': superAdminId,
        'desde': ServerValue.timestamp,
        'indefinida': duracion.duracion == null,
        'hasta': duracion.duracion == null
            ? null
            : ahora.add(duracion.duracion!).millisecondsSinceEpoch,
      },
    };

    String? reservaCancelada;
    final reservaId = (await _root.child('reservasVigentes/$uid').get()).value
        ?.toString();
    if (reservaId != null) {
      final datos = (await _root.child('reservas/$reservaId').get()).value;
      if (datos is Map && datos['estado'] == EstadoReserva.activa.valor) {
        reservaCancelada = reservaId;
        final espacioId = datos['espacio']?.toString();
        cambios.addAll({
          'reservas/$reservaId/estado': EstadoReserva.canceladaAdmin.valor,
          'reservas/$reservaId/canceladaPor': superAdminId,
          'reservas/$reservaId/finalizadaEn': ServerValue.timestamp,
          'reservasVigentes/$uid': null,
          if (espacioId != null && espacioId.isNotEmpty) ...{
            'espacios/$espacioId/estado': EstadoEspacio.disponible.valor,
            'espacios/$espacioId/usuarioId': null,
            'espacios/$espacioId/reservaId': null,
            'espacios/$espacioId/expiraEn': null,
          },
        });
      }
    }

    final logId = _root.child('historialAuditoria').push().key!;
    cambios['historialAuditoria/$logId'] = {
      'accion': AccionAuditoria.suspenderCuenta.valor,
      'usuarioId': uid,
      'superAdminId': superAdminId,
      'motivo': '$motivo (${duracion.etiqueta})',
      'reservaId': reservaCancelada,
      'timestamp': ServerValue.timestamp,
    };
    await _root.update(cambios);
  }

  /// Quita la suspensión de [uid] (en cualquier momento), con auditoría.
  Future<void> revocar({
    required String uid,
    required String motivo,
    required String superAdminId,
  }) {
    final logId = _root.child('historialAuditoria').push().key!;
    return _root.update({
      'suspensiones/$uid': null,
      'historialAuditoria/$logId': {
        'accion': AccionAuditoria.revocarSuspension.valor,
        'usuarioId': uid,
        'superAdminId': superAdminId,
        'motivo': motivo,
        'timestamp': ServerValue.timestamp,
      },
    });
  }
}
