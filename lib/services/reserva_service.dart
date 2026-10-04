import 'dart:developer' as developer;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';
import '../models/reserva.dart';
import 'reloj_servidor.dart';

/// El espacio que se intentó reservar ya no está disponible (otro usuario lo
/// tomó primero, o no existe).
class EspacioNoDisponibleException implements Exception {
  const EspacioNoDisponibleException(this.codigo);

  /// Código del espacio, p. ej. `S1-007`.
  final String codigo;

  @override
  String toString() => 'El espacio $codigo ya no está disponible';
}

/// La cuenta ya tiene una reserva activa o en curso (quizás hecha desde otro
/// dispositivo con la misma cuenta).
class ReservaVigenteException implements Exception {
  const ReservaVigenteException();

  @override
  String toString() => 'Ya tienes una reserva activa';
}

/// Acceso a `reservas/` y a los cambios de `espacios/` que las acompañan.
///
/// Realtime Database no tiene transacciones sobre varios nodos, así que:
/// - Crear una reserva primero reclama `reservasVigentes/{uid}` (una sola
///   reserva activa por cuenta, aunque la cuenta esté abierta en varios
///   dispositivos), luego el espacio con una transacción sobre
///   `espacios/{n}` (solo gana quien lo encuentra disponible) y al final
///   escribe la reserva; si un paso falla, se deshacen los anteriores.
/// - Toda forma de terminar una reserva (cancelar, expirar, salida) libera
///   `reservasVigentes/{uid}` en la misma escritura.
/// - El resto de operaciones (cancelar, entrada, salida, expirar) escriben
///   reserva y espacio en un único `update()` multi-ruta: se aplica todo o
///   nada.
class ReservaService {
  ReservaService({FirebaseDatabase? db})
    : _root = (db ?? FirebaseDatabase.instance).ref();

  final DatabaseReference _root;

  DatabaseReference get _reservas => _root.child('reservas');
  DatabaseReference get _espacios => _root.child('espacios');

  /// `reservasVigentes/{uid}` = id de la reserva activa o en curso de la
  /// cuenta; no existe si no tiene ninguna.
  DatabaseReference get _vigentes => _root.child('reservasVigentes');

  /// Id de la reserva vigente de [uid] (o `null`), en vivo. Permite que todos
  /// los dispositivos con la misma cuenta vean la misma reserva.
  Stream<String?> escucharReservaVigenteDe(String uid) => _vigentes
      .child(uid)
      .onValue
      .map((evento) => evento.snapshot.value?.toString());

  /// Todas las reservas, en el orden en que llegan del snapshot. Las que
  /// tienen datos inválidos se omiten (y se registran en el log).
  Future<List<Reserva>> obtenerReservas() async {
    final snapshot = await _reservas.get();
    return _listaDesdeValor(snapshot.exists ? snapshot.value : null);
  }

  /// Solo las reservas de [uid], con una consulta: no descarga las de otros
  /// usuarios (privacidad; y las reglas de seguridad no permiten a un
  /// estudiante leer `reservas/` completo). Requiere `.indexOn: ["usuarioId"]`
  /// en las reglas; sin él Firebase filtra en el cliente y avisa en el log.
  Future<List<Reserva>> obtenerReservasDeUsuario(String uid) async {
    final snapshot = await _reservas
        .orderByChild('usuarioId')
        .equalTo(uid)
        .get();
    final reservas = <Reserva>[];
    for (final hijo in snapshot.children) {
      final reserva = _reservaODescartar(hijo.key!, hijo.value);
      if (reserva != null) reservas.add(reserva);
    }
    return reservas;
  }

  /// Emite la lista completa cada vez que cambia cualquier reserva.
  Stream<List<Reserva>> escucharReservas() => _reservas.onValue.map(
    (evento) => _listaDesdeValor(evento.snapshot.value),
  );

  /// Devuelve `null` si la reserva no existe. Lanza [FormatException] si
  /// existe pero sus datos son inválidos.
  Future<Reserva?> obtenerReserva(String id) async {
    final snapshot = await _reservas.child(id).get();
    if (!snapshot.exists) return null;
    return Reserva.fromMap(id, snapshot.value as Map);
  }

  /// Emite `null` si la reserva no existe o sus datos son inválidos.
  Stream<Reserva?> escucharReserva(String id) =>
      _reservas.child(id).onValue.map((evento) {
        final snapshot = evento.snapshot;
        if (!snapshot.exists) return null;
        return _reservaODescartar(id, snapshot.value);
      });

  /// Reclama la reserva vigente de la cuenta y el espacio, y guarda la
  /// reserva.
  ///
  /// Lanza [ReservaVigenteException] si la cuenta ya tiene una reserva activa
  /// o en curso, y [EspacioNoDisponibleException] si el espacio no está
  /// disponible (p. ej. otro usuario lo reservó un instante antes). Si falla
  /// un paso, deshace los anteriores y relanza el error.
  Future<void> crearReserva(Reserva reserva) async {
    final espacioId = reserva.espacioId;

    await _reclamarVigente(reserva.usuarioId, reserva.id);

    // Trae el valor real del servidor a la caché antes de la transacción.
    final DataSnapshot previo;
    final TransactionResult resultado;
    try {
      previo = await _espacios.child(espacioId).get();
      if (!previo.exists) {
        throw EspacioNoDisponibleException(reserva.codigoEspacio);
      }
      resultado = await _espacios.child(espacioId).runTransaction((actual) {
        // La primera ejecución puede recibir `null` desde la caché local aunque
        // el nodo exista: se propone "sin cambios" y el servidor la reintenta
        // con el valor real. Si de verdad no existe, se detecta abajo.
        if (actual == null) return Transaction.success(null);
        if (actual is! Map) return Transaction.abort();

        final espacio = Map<String, dynamic>.from(actual);
        if (EstadoEspacio.fromValor(espacio['estado']) !=
                EstadoEspacio.disponible ||
            espacio['fueraDeServicio'] == true) {
          return Transaction.abort();
        }
        espacio['estado'] = EstadoEspacio.reservado.valor;
        espacio['usuarioId'] = reserva.usuarioId;
        espacio['reservaId'] = reserva.id;
        espacio['expiraEn'] = reserva.fechaExpiracion.millisecondsSinceEpoch;
        return Transaction.success(espacio);
      });
    } catch (_) {
      await _liberarVigenteSiEs(reserva.usuarioId, reserva.id);
      rethrow;
    }

    final valorFinal = resultado.snapshot.value;
    final reclamado =
        resultado.committed &&
        valorFinal is Map &&
        valorFinal['reservaId'] == reserva.id;
    if (!reclamado) {
      await _liberarVigenteSiEs(reserva.usuarioId, reserva.id);
      throw EspacioNoDisponibleException(reserva.codigoEspacio);
    }

    try {
      await _reservas.child(reserva.id).set(reserva.toMap());
    } catch (_) {
      await _liberarEspacioSiEsDe(espacioId, reserva.id);
      await _liberarVigenteSiEs(reserva.usuarioId, reserva.id);
      rethrow;
    }
  }

  /// Marca [reservaId] como la reserva vigente de [uid], solo si no tenía
  /// otra. Si el puntero existente apunta a una reserva que ya terminó (o que
  /// no existe), lo limpia y reintenta una vez.
  Future<void> _reclamarVigente(String uid, String reservaId) async {
    final ref = _vigentes.child(uid);
    for (var intento = 0; intento < 2; intento++) {
      await ref.get(); // valor real en la caché antes de la transacción
      final resultado = await ref.runTransaction(
        (actual) => actual == null
            ? Transaction.success(reservaId)
            : Transaction.abort(),
      );
      final actual = resultado.snapshot.value?.toString();
      if (resultado.committed && actual == reservaId) return;
      if (actual == null) continue;

      // ¿La reserva apuntada sigue vigente?
      Reserva? existente;
      try {
        existente = await obtenerReserva(actual);
      } catch (_) {
        existente = null; // no existe (las reglas no dejan leerla) o inválida
      }
      if (existente != null && existente.estaVigente) {
        throw const ReservaVigenteException();
      }
      // Puntero huérfano: las reglas solo permiten borrarlo si su reserva ya
      // terminó, así que esto nunca libera una reserva vigente.
      await ref.remove();
    }
    throw const ReservaVigenteException();
  }

  /// Deshace [_reclamarVigente] si el puntero sigue siendo [reservaId].
  Future<void> _liberarVigenteSiEs(String uid, String reservaId) async {
    try {
      await _vigentes
          .child(uid)
          .runTransaction(
            (actual) => actual?.toString() == reservaId
                ? Transaction.success(null)
                : Transaction.abort(),
          );
    } catch (e) {
      developer.log(
        'No se pudo liberar la reserva vigente de $uid ($reservaId): $e',
        name: 'ReservaService',
      );
    }
  }

  /// Marca la reserva como `cancelada` (o `cancelada_admin` si [porAdmin]) y
  /// libera el espacio (atómico).
  Future<void> cancelarReserva({
    required String reservaId,
    required String espacioId,
    required String usuarioId,
    bool porAdmin = false,
  }) {
    final estado = porAdmin
        ? EstadoReserva.canceladaAdmin
        : EstadoReserva.cancelada;
    return _root.update({
      'reservas/$reservaId/estado': estado.valor,
      if (_uidActual != null) 'reservas/$reservaId/canceladaPor': _uidActual,
      'reservas/$reservaId/finalizadaEn': ServerValue.timestamp,
      ..._rutasFinalizar(espacioId, usuarioId),
    });
  }

  /// Quien hace la operación (para registrar quién validó o canceló).
  String? get _uidActual => FirebaseAuth.instance.currentUser?.uid;

  /// Si la reserva sigue `activa`, libera el espacio, la marca como
  /// `expirada` (atómico) y devuelve `true`. En cualquier otro caso (p. ej.
  /// ya está `en_curso`) no hace nada y devuelve `false`.
  Future<bool> expirarReserva(String reservaId) async {
    final reserva = await obtenerReserva(reservaId);
    if (reserva == null || reserva.estado != EstadoReserva.activa) return false;

    await _marcarExpirada(reservaId, reserva.espacioId, reserva.usuarioId);
    return true;
  }

  /// Expiración "perezosa": revisa [espacios] (recién leídos) y expira las
  /// reservas cuyo límite para validar el ingreso ya pasó. La llama cualquier
  /// pantalla que lea `espacios/`, así ningún espacio queda reservado para
  /// siempre aunque el dueño de la reserva cierre la app. Devuelve cuántas
  /// expiró. Los errores de una reserva no detienen las demás.
  ///
  /// Mientras no existan las reglas de seguridad (paso 7), una entrada
  /// registrada en el mismo instante del vencimiento podría cruzarse con la
  /// expiración; las reglas lo impiden comparando `expiraEn` con `now` del
  /// servidor en ambas operaciones.
  Future<int> expirarVencidas(Iterable<Espacio> espacios) async {
    final ahora = RelojServidor.ahora();
    var expiradas = 0;

    for (final espacio in espacios) {
      final reservaId = espacio.reservaId;
      if (espacio.estado != EstadoEspacio.reservado || reservaId == null) {
        continue;
      }
      try {
        if (espacio.expiraEn != null) {
          if (!espacio.reservaVencidaEn(ahora)) continue;
          await _marcarExpirada(reservaId, espacio.id, espacio.usuarioId);
          expiradas++;
        } else {
          // Reservas creadas antes de guardar `expiraEn` en el espacio: hay
          // que leer la reserva (con las reglas del paso 7 solo podrá un
          // admin o el dueño; para los demás falla y se ignora).
          final reserva = await obtenerReserva(reservaId);
          if (reserva != null && reserva.vencidaEn(ahora)) {
            await _marcarExpirada(reservaId, espacio.id, reserva.usuarioId);
            expiradas++;
          }
        }
      } catch (e) {
        developer.log(
          'No se pudo expirar la reserva $reservaId: $e',
          name: 'ReservaService',
        );
      }
    }
    return expiradas;
  }

  /// Reserva `expirada` + espacio libre, en un solo `update()`.
  Future<void> _marcarExpirada(
    String reservaId,
    String espacioId,
    String? usuarioId,
  ) {
    return _root.update({
      'reservas/$reservaId/estado': EstadoReserva.expirada.valor,
      'reservas/$reservaId/finalizadaEn': ServerValue.timestamp,
      ..._rutasFinalizar(espacioId, usuarioId),
    });
  }

  /// Registra el ingreso al parqueadero (atómico): marca el espacio como
  /// ocupado y pasa la reserva a `en_curso`.
  ///
  /// Se escribe campo por campo (no el nodo completo) para conservar
  /// `sotano` y `numero` del espacio.
  Future<void> registrarEntrada({
    required String reservaId,
    required String espacioId,
    required String usuarioId,
    required DateTime ahora,
  }) {
    return _root.update({
      'espacios/$espacioId/estado': EstadoEspacio.ocupado.valor,
      'espacios/$espacioId/usuarioId': usuarioId,
      'espacios/$espacioId/reservaId': reservaId,
      'espacios/$espacioId/horaEntrada': ahora.toIso8601String(),
      'espacios/$espacioId/expiraEn': null,
      'reservas/$reservaId/horaEntrada': ahora.toIso8601String(),
      'reservas/$reservaId/estado': EstadoReserva.enCurso.valor,
      'reservas/$reservaId/fecha': _fechaTexto(ahora),
      if (_uidActual != null) 'reservas/$reservaId/entradaPor': _uidActual,
    });
  }

  /// Registra la salida (atómico): deja el espacio disponible y pasa la
  /// reserva a `completada`.
  Future<void> registrarSalida({
    required String reservaId,
    required String espacioId,
    required String usuarioId,
    required DateTime ahora,
    required String tiempoTotal,
  }) {
    return _root.update({
      ..._rutasFinalizar(espacioId, usuarioId),
      'espacios/$espacioId/horaEntrada': null,
      'reservas/$reservaId/horaSalida': ahora.toIso8601String(),
      'reservas/$reservaId/estado': EstadoReserva.completada.valor,
      'reservas/$reservaId/tiempoTotal': tiempoTotal,
      'reservas/$reservaId/fecha': _fechaTexto(ahora),
      if (_uidActual != null) 'reservas/$reservaId/salidaPor': _uidActual,
      'reservas/$reservaId/finalizadaEn': ServerValue.timestamp,
    });
  }

  /// Rutas (relativas a la raíz) para terminar una reserva en un `update()`
  /// multi-ruta: liberan el espacio y la reserva vigente de la cuenta.
  Map<String, Object?> _rutasFinalizar(String espacioId, String? usuarioId) => {
    if (usuarioId != null && usuarioId.isNotEmpty)
      'reservasVigentes/$usuarioId': null,
    'espacios/$espacioId/estado': EstadoEspacio.disponible.valor,
    'espacios/$espacioId/usuarioId': null,
    'espacios/$espacioId/reservaId': null,
    'espacios/$espacioId/expiraEn': null,
  };

  /// Deshace el reclamo de [crearReserva]: libera el espacio solo si sigue
  /// reservado por [reservaId]. Si falla (p. ej. sin conexión), el espacio
  /// queda reservado apuntando a una reserva inexistente y se registra en el
  /// log.
  Future<void> _liberarEspacioSiEsDe(String espacioId, String reservaId) async {
    try {
      await _espacios.child(espacioId).runTransaction((actual) {
        if (actual == null) return Transaction.success(null);
        if (actual is! Map || actual['reservaId'] != reservaId) {
          return Transaction.abort();
        }
        // Conserva sotano/numero; quita solo los datos de la reserva.
        final espacio = Map<String, dynamic>.from(actual)
          ..['estado'] = EstadoEspacio.disponible.valor
          ..remove('usuarioId')
          ..remove('reservaId')
          ..remove('expiraEn');
        return Transaction.success(espacio);
      });
    } catch (e) {
      developer.log(
        'No se pudo liberar el espacio $espacioId tras fallar la reserva '
        '$reservaId: $e',
        name: 'ReservaService',
      );
    }
  }

  List<Reserva> _listaDesdeValor(Object? valor) {
    if (valor is! Map) return [];
    final reservas = <Reserva>[];
    for (final entrada in valor.entries) {
      final reserva = _reservaODescartar(entrada.key.toString(), entrada.value);
      if (reserva != null) reservas.add(reserva);
    }
    return reservas;
  }

  Reserva? _reservaODescartar(String id, Object? valor) {
    if (valor is! Map) return null;
    try {
      return Reserva.fromMap(id, valor);
    } on FormatException catch (e) {
      developer.log('Reserva omitida: ${e.message}', name: 'ReservaService');
      return null;
    }
  }

  /// Formato `d/m/yyyy`, el mismo que usan las pantallas.
  static String _fechaTexto(DateTime fecha) =>
      '${fecha.day}/${fecha.month}/${fecha.year}';
}
