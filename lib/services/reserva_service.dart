import 'dart:developer' as developer;

import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';
import '../models/reserva.dart';

/// El espacio que se intentó reservar ya no está disponible (otro usuario lo
/// tomó primero, o no existe).
class EspacioNoDisponibleException implements Exception {
  const EspacioNoDisponibleException(this.espacio);

  final int espacio;

  @override
  String toString() => 'El espacio #$espacio ya no está disponible';
}

/// Acceso a `reservas/` y a los cambios de `espacios/` que las acompañan.
///
/// Realtime Database no tiene transacciones sobre varios nodos, así que:
/// - Crear una reserva reclama el espacio con una transacción sobre
///   `espacios/{n}` (solo gana quien lo encuentra disponible) y luego escribe
///   la reserva; si esa escritura falla, se libera el espacio.
/// - El resto de operaciones (cancelar, entrada, salida, expirar) escriben
///   reserva y espacio en un único `update()` multi-ruta: se aplica todo o
///   nada.
class ReservaService {
  ReservaService({FirebaseDatabase? db})
    : _root = (db ?? FirebaseDatabase.instance).ref();

  final DatabaseReference _root;

  DatabaseReference get _reservas => _root.child('reservas');
  DatabaseReference get _espacios => _root.child('espacios');

  /// Todas las reservas, en el orden en que llegan del snapshot. Las que
  /// tienen datos inválidos se omiten (y se registran en el log).
  Future<List<Reserva>> obtenerReservas() async {
    final snapshot = await _reservas.get();
    return _listaDesdeValor(snapshot.exists ? snapshot.value : null);
  }

  Future<List<Reserva>> obtenerReservasDeUsuario(String uid) async {
    final reservas = await obtenerReservas();
    return reservas.where((r) => r.usuarioId == uid).toList();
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

  /// Reclama el espacio y guarda la reserva.
  ///
  /// Lanza [EspacioNoDisponibleException] si el espacio no está disponible
  /// (p. ej. otro usuario lo reservó un instante antes). Si falla la
  /// escritura de la reserva, libera el espacio y relanza el error.
  Future<void> crearReserva(Reserva reserva) async {
    final espacioId = reserva.espacio.toString();

    final resultado = await _espacios.child(espacioId).runTransaction((
      actual,
    ) {
      // La primera ejecución puede recibir `null` desde la caché local aunque
      // el nodo exista: se propone "sin cambios" y el servidor la reintenta
      // con el valor real. Si de verdad no existe, se detecta abajo.
      if (actual == null) return Transaction.success(null);
      if (actual is! Map) return Transaction.abort();

      final espacio = Map<String, dynamic>.from(actual);
      if (EstadoEspacio.fromValor(espacio['estado']) !=
          EstadoEspacio.disponible) {
        return Transaction.abort();
      }
      espacio['estado'] = EstadoEspacio.reservado.valor;
      espacio['usuarioId'] = reserva.usuarioId;
      espacio['reservaId'] = reserva.id;
      return Transaction.success(espacio);
    });

    final valorFinal = resultado.snapshot.value;
    final reclamado =
        resultado.committed &&
        valorFinal is Map &&
        valorFinal['reservaId'] == reserva.id;
    if (!reclamado) throw EspacioNoDisponibleException(reserva.espacio);

    try {
      await _reservas.child(reserva.id).set(reserva.toMap());
    } catch (_) {
      await _liberarEspacioSiEsDe(espacioId, reserva.id);
      rethrow;
    }
  }

  /// Marca la reserva como `cancelada` (o `cancelada_admin` si [porAdmin]) y
  /// libera el espacio (atómico).
  Future<void> cancelarReserva({
    required String reservaId,
    required String espacioId,
    bool porAdmin = false,
  }) {
    final estado = porAdmin
        ? EstadoReserva.canceladaAdmin
        : EstadoReserva.cancelada;
    return _root.update({
      'reservas/$reservaId/estado': estado.valor,
      ..._rutasLiberarEspacio(espacioId),
    });
  }

  /// Si la reserva sigue `activa`, libera el espacio, la marca como
  /// `expirada` (atómico) y devuelve `true`. En cualquier otro caso (p. ej.
  /// ya está `en_curso`) no hace nada y devuelve `false`.
  Future<bool> expirarReserva(String reservaId) async {
    final reserva = await obtenerReserva(reservaId);
    if (reserva == null || reserva.estado != EstadoReserva.activa) return false;

    await _root.update({
      'reservas/$reservaId/estado': EstadoReserva.expirada.valor,
      ..._rutasLiberarEspacio(reserva.espacio.toString()),
    });
    return true;
  }

  /// Registra el ingreso al parqueadero (atómico): sobrescribe el nodo del
  /// espacio como ocupado y pasa la reserva a `en_curso`.
  Future<void> registrarEntrada({
    required String reservaId,
    required String espacioId,
    required String usuarioId,
    required DateTime ahora,
  }) {
    return _root.update({
      // Ruta al nodo completo: reemplaza el espacio, igual que un set().
      'espacios/$espacioId': {
        'estado': EstadoEspacio.ocupado.valor,
        'usuarioId': usuarioId,
        'reservaId': reservaId,
        'horaEntrada': ahora.toIso8601String(),
      },
      'reservas/$reservaId/horaEntrada': ahora.toIso8601String(),
      'reservas/$reservaId/estado': EstadoReserva.enCurso.valor,
      'reservas/$reservaId/fecha': _fechaTexto(ahora),
    });
  }

  /// Registra la salida (atómico): deja el nodo del espacio solo con estado
  /// disponible y pasa la reserva a `completada`.
  Future<void> registrarSalida({
    required String reservaId,
    required String espacioId,
    required DateTime ahora,
    required String tiempoTotal,
  }) {
    return _root.update({
      // Ruta al nodo completo: reemplaza el espacio, igual que un set().
      'espacios/$espacioId': {'estado': EstadoEspacio.disponible.valor},
      'reservas/$reservaId/horaSalida': ahora.toIso8601String(),
      'reservas/$reservaId/estado': EstadoReserva.completada.valor,
      'reservas/$reservaId/tiempoTotal': tiempoTotal,
      'reservas/$reservaId/fecha': _fechaTexto(ahora),
    });
  }

  /// Rutas (relativas a la raíz) para liberar un espacio en un `update()`
  /// multi-ruta.
  Map<String, Object?> _rutasLiberarEspacio(String espacioId) => {
    'espacios/$espacioId/estado': EstadoEspacio.disponible.valor,
    'espacios/$espacioId/usuarioId': null,
    'espacios/$espacioId/reservaId': null,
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
        return Transaction.success({'estado': EstadoEspacio.disponible.valor});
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
