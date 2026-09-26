import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';

/// No se puede eliminar un espacio reservado u ocupado.
class EspacioNoEliminableException implements Exception {
  const EspacioNoEliminableException(this.espacioId);

  final String espacioId;

  @override
  String toString() =>
      'El espacio $espacioId tiene una reserva o está ocupado; libéralo antes '
      'de eliminarlo';
}

/// Acceso de lectura a `espacios/` y su inicialización.
///
/// Los cambios de estado de un espacio que ocurren por una reserva
/// (reservar, cancelar, entrada, salida, expiración) están en
/// `ReservaService`, porque siempre van junto con el cambio de la reserva.
class EspacioService {
  EspacioService({FirebaseDatabase? db})
    : _espacios = (db ?? FirebaseDatabase.instance).ref('espacios');

  final DatabaseReference _espacios;

  Future<List<Espacio>> obtenerEspacios() async {
    final snapshot = await _espacios.get();
    return Espacio.listFromSnapshotValue(snapshot.value);
  }

  /// Emite la lista completa cada vez que cambia cualquier espacio.
  Stream<List<Espacio>> escucharEspacios() => _espacios.onValue.map(
    (evento) => Espacio.listFromSnapshotValue(evento.snapshot.value),
  );

  Future<bool> existenEspacios() async => (await _espacios.get()).exists;

  /// Crea los espacios [desde]..[hasta] del [sotano] que todavía no existan
  /// (disponibles). Devuelve los ids creados y cuántos ya existían. Solo lo
  /// permite a un `super_admin` (reglas).
  Future<({List<String> creados, int existentes})> crearEspacios({
    required int sotano,
    required int desde,
    required int hasta,
  }) async {
    final actuales = (await obtenerEspacios()).map((e) => e.id).toSet();
    final nodos = <String, Object?>{};
    final creados = <String>[];
    var existentes = 0;
    for (var numero = desde; numero <= hasta; numero++) {
      final espacio = Espacio(
        id: Espacio.idPara(sotano, numero),
        sotano: sotano,
        numero: numero,
      );
      if (actuales.contains(espacio.id)) {
        existentes++;
        continue;
      }
      nodos[espacio.id] = espacio.toMap();
      creados.add(espacio.id);
    }
    if (nodos.isNotEmpty) await _espacios.update(nodos);
    return (creados: creados, existentes: existentes);
  }

  /// Elimina el espacio solo si está **disponible**, con una transacción: si
  /// alguien lo reserva en ese mismo instante, no se borra. Lanza
  /// [EspacioNoEliminableException] si no está disponible (hay que liberarlo
  /// antes con un override, que cancela su reserva y queda auditado).
  Future<void> eliminarEspacio(String espacioId) async {
    final ref = _espacios.child(espacioId);
    await ref.get(); // valor real en la caché antes de la transacción
    final resultado = await ref.runTransaction((actual) {
      if (actual == null) return Transaction.success(null);
      if (actual is Map &&
          EstadoEspacio.fromValor(actual['estado']) ==
              EstadoEspacio.disponible) {
        return Transaction.success(null);
      }
      return Transaction.abort();
    });
    if (!resultado.committed) throw EspacioNoEliminableException(espacioId);
  }

  /// Distribución inicial del edificio: 2 sótanos × 100 espacios. Solo se usa
  /// para poblar `espacios/` cuando está vacío; después la capacidad es la
  /// cantidad de nodos que existan (el `super_admin` crea/elimina espacios).
  static const sotanosIniciales = 2;
  static const espaciosPorSotanoIniciales = 100;

  /// Crea [sotanos] × [porSotano] espacios disponibles (`S1-001` …) en un
  /// solo `update()`.
  Future<void> crearEspaciosIniciales({
    int sotanos = sotanosIniciales,
    int porSotano = espaciosPorSotanoIniciales,
  }) {
    final nodos = <String, Object?>{};
    for (var sotano = 1; sotano <= sotanos; sotano++) {
      for (var numero = 1; numero <= porSotano; numero++) {
        final espacio = Espacio(
          id: Espacio.idPara(sotano, numero),
          sotano: sotano,
          numero: numero,
        );
        nodos[espacio.id] = espacio.toMap();
      }
    }
    return _espacios.update(nodos);
  }
}
