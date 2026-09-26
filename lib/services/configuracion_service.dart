import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../models/registro_auditoria.dart';

/// Parámetros que el `super_admin` cambia desde la app
/// (`configuracion/`), sin recompilar.
///
/// Hoy: la duración de la reserva (plazo para llegar y validar el ingreso
/// con el QR), igual para todos los usuarios.
class ConfiguracionService {
  ConfiguracionService({FirebaseDatabase? db})
    : _root = (db ?? FirebaseDatabase.instance).ref();

  final DatabaseReference _root;

  static const duracionPorDefectoMin = 10;
  static const duracionMinimaMin = 1;

  /// Las reglas de seguridad rechazan plazos mayores.
  static const duracionMaximaMin = 30;

  static int _duracionMin = duracionPorDefectoMin;
  static StreamSubscription<DatabaseEvent>? _suscripcion;

  /// Última duración conocida (la de Firebase si ya se leyó; si no, 10 min).
  static Duration get duracionReserva => Duration(minutes: _duracionMin);

  static int _normalizar(Object? valor) => valor is num
      ? valor.toInt().clamp(duracionMinimaMin, duracionMaximaMin)
      : duracionPorDefectoMin;

  /// Mantiene [duracionReserva] al día. Se llama con la sesión ya iniciada
  /// (las reglas exigen sesión para leer `configuracion/`).
  static void iniciar([FirebaseDatabase? db]) {
    _suscripcion ??= (db ?? FirebaseDatabase.instance)
        .ref('configuracion/duracionReservaMin')
        .onValue
        .listen(
          (evento) => _duracionMin = _normalizar(evento.snapshot.value),
          // Si falla (p. ej. sin sesión), se reintenta en el próximo iniciar().
          onError: (_) => _suscripcion = null,
        );
  }

  /// Duración vigente leída del servidor en este momento (al reservar).
  Future<Duration> leerDuracionReserva() async {
    try {
      final snapshot = await _root
          .child('configuracion/duracionReservaMin')
          .get();
      _duracionMin = _normalizar(snapshot.value);
    } catch (_) {
      // Sin conexión: se usa la última conocida.
    }
    return duracionReserva;
  }

  Stream<int> escucharDuracionMin() => _root
      .child('configuracion/duracionReservaMin')
      .onValue
      .map((evento) => _normalizar(evento.snapshot.value));

  /// Guarda la nueva duración y la registra en la auditoría, en un solo
  /// `update()`. Aplica a las reservas que se hagan desde ahora.
  Future<void> guardarDuracion({
    required int minutos,
    required int anterior,
    required String superAdminId,
  }) {
    final logId = _root.child('historialAuditoria').push().key!;
    return _root.update({
      'configuracion/duracionReservaMin': minutos,
      'configuracion/actualizadoPor': superAdminId,
      'configuracion/actualizadoEn': ServerValue.timestamp,
      'historialAuditoria/$logId': {
        'accion': AccionAuditoria.cambiarDuracion.valor,
        'superAdminId': superAdminId,
        'motivo': 'Duración de la reserva: $anterior → $minutos min',
        'timestamp': ServerValue.timestamp,
      },
    });
  }
}
