import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

/// Hora corregida con el reloj del servidor de Firebase.
///
/// El reloj del celular puede estar adelantado o atrasado; para calcular y
/// comparar vencimientos de reservas se usa [ahora], que suma el desfase que
/// Firebase publica en `.info/serverTimeOffset`. Mientras no se conozca el
/// desfase (p. ej. sin conexión) se usa la hora del celular.
class RelojServidor {
  RelojServidor._();

  static int _desfaseMs = 0;
  static StreamSubscription<DatabaseEvent>? _suscripcion;

  /// Empieza a escuchar el desfase. Se llama una vez al iniciar la app.
  static void iniciar([FirebaseDatabase? db]) {
    _suscripcion ??= (db ?? FirebaseDatabase.instance)
        .ref('.info/serverTimeOffset')
        .onValue
        .listen((evento) {
          final valor = evento.snapshot.value;
          if (valor is num) _desfaseMs = valor.toInt();
        });
  }

  static DateTime ahora() =>
      DateTime.now().add(Duration(milliseconds: _desfaseMs));

  /// Cuánto va adelantado el servidor respecto al reloj del celular.
  static Duration get desfase => Duration(milliseconds: _desfaseMs);

  /// Convierte un instante del servidor al reloj del celular (para lo que
  /// dispara el propio Android, como las alarmas de los avisos).
  static DateTime enRelojDelCelular(DateTime instanteServidor) =>
      instanteServidor.subtract(desfase);
}
