import 'package:firebase_database/firebase_database.dart';

import '../models/espacio.dart';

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
