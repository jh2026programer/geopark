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

  /// Emite el estado de un solo espacio cada vez que cambia.
  Stream<EstadoEspacio> escucharEstado(int numero) => _espacios
      .child(numero.toString())
      .child('estado')
      .onValue
      .map((evento) => EstadoEspacio.fromValor(evento.snapshot.value));

  Future<bool> existenEspacios() async => (await _espacios.get()).exists;

  /// Crea los espacios `1..cantidad` como disponibles, uno por uno.
  Future<void> crearEspacios(int cantidad) async {
    for (var i = 1; i <= cantidad; i++) {
      await _espacios.child(i.toString()).set({
        'estado': EstadoEspacio.disponible.valor,
      });
    }
  }
}
