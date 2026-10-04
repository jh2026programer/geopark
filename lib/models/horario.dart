/// Horario del parqueadero (`configuracion/horario`). Fuera de él no se puede
/// iniciar una reserva (lo imponen también las reglas del servidor).
///
/// Las horas se guardan en minutos desde la medianoche y se interpretan en
/// hora de Colombia (UTC−5, sin horario de verano), igual que en las reglas.
/// Los días van de 0 = domingo a 6 = sábado.
class HorarioParqueadero {
  const HorarioParqueadero({
    required this.aperturaMin,
    required this.cierreMin,
    required this.dias,
  });

  final int aperturaMin;
  final int cierreMin;
  final Set<int> dias;

  /// Lunes a viernes, 6:00 a. m. a 10:00 p. m. (lo que mostraba la app).
  static const porDefecto = HorarioParqueadero(
    aperturaMin: 6 * 60,
    cierreMin: 22 * 60,
    dias: {1, 2, 3, 4, 5},
  );

  static const nombresDias = [
    'domingo',
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
  ];
  static const iniciales = ['D', 'L', 'M', 'X', 'J', 'V', 'S'];

  /// Desfase de Colombia respecto a UTC.
  static const _desfase = Duration(hours: -5);

  bool get esValido =>
      aperturaMin >= 0 &&
      cierreMin <= 24 * 60 &&
      cierreMin > aperturaMin &&
      dias.isNotEmpty;

  factory HorarioParqueadero.fromMap(Object? valor) {
    if (valor is! Map) return porDefecto;
    final apertura = valor['aperturaMin'];
    final cierre = valor['cierreMin'];
    final dias = valor['dias'];
    final horario = HorarioParqueadero(
      aperturaMin: apertura is num ? apertura.toInt() : porDefecto.aperturaMin,
      cierreMin: cierre is num ? cierre.toInt() : porDefecto.cierreMin,
      dias: dias is Map
          ? {
              for (var d = 0; d < 7; d++)
                if (dias['d$d'] == true) d,
            }
          : porDefecto.dias,
    );
    return horario.esValido ? horario : porDefecto;
  }

  Map<String, Object> toMap() => {
    'aperturaMin': aperturaMin,
    'cierreMin': cierreMin,
    'dias': {for (var d = 0; d < 7; d++) 'd$d': dias.contains(d)},
  };

  /// Fecha y hora "de pared" en Colombia para un instante (los campos del
  /// `DateTime` devuelto son los de Colombia).
  static DateTime enColombia(DateTime instante) =>
      instante.toUtc().add(_desfase);

  static int _diaSemana(DateTime colombia) => colombia.weekday % 7;

  static int _minutoDelDia(DateTime colombia) =>
      colombia.hour * 60 + colombia.minute;

  bool abiertoEn(DateTime instante) {
    final c = enColombia(instante);
    final m = _minutoDelDia(c);
    return dias.contains(_diaSemana(c)) && m >= aperturaMin && m < cierreMin;
  }

  /// Tiempo que falta para cerrar (si está abierto).
  Duration? faltaParaCerrar(DateTime instante) {
    if (!abiertoEn(instante)) return null;
    final c = enColombia(instante);
    return Duration(minutes: cierreMin - _minutoDelDia(c)) -
        Duration(seconds: c.second);
  }

  /// Próxima apertura (hora de Colombia), o `null` si está abierto.
  DateTime? proximaApertura(DateTime instante) {
    if (abiertoEn(instante)) return null;
    final c = enColombia(instante);
    final hoy = DateTime.utc(c.year, c.month, c.day);
    for (var i = 0; i <= 7; i++) {
      final dia = hoy.add(Duration(days: i));
      if (!dias.contains(_diaSemana(dia))) continue;
      final apertura = dia.add(Duration(minutes: aperturaMin));
      if (apertura.isAfter(c)) return apertura;
    }
    return null;
  }

  static String hora(int minutos) {
    final h = minutos ~/ 60, m = minutos % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final sufijo = h < 12 || h == 24 ? 'a. m.' : 'p. m.';
    return '$h12:${m.toString().padLeft(2, '0')} $sufijo';
  }

  String get textoHoras => '${hora(aperturaMin)} – ${hora(cierreMin)}';

  /// "Lunes a viernes", "Todos los días", "Lunes, miércoles y viernes".
  String get textoDias {
    if (dias.length == 7) return 'Todos los días';
    final orden = [1, 2, 3, 4, 5, 6, 0].where(dias.contains).toList();
    // Días seguidos (de lunes a domingo): "Lunes a sábado".
    final posiciones = orden.map((d) => d == 0 ? 7 : d).toList();
    final seguidos =
        orden.length >= 3 &&
        posiciones.last - posiciones.first == posiciones.length - 1;
    String nombre(int d) => nombresDias[d];
    String mayuscula(String t) => t[0].toUpperCase() + t.substring(1);
    if (seguidos) {
      return mayuscula('${nombre(orden.first)} a ${nombre(orden.last)}');
    }
    if (orden.length == 1) return mayuscula(nombre(orden.first));
    final nombres = orden.map(nombre).toList();
    return mayuscula(
      '${nombres.sublist(0, nombres.length - 1).join(', ')} y ${nombres.last}',
    );
  }

  /// "Abre hoy a las 6:00 a. m." / "Abre el lunes a las 6:00 a. m."
  String textoProximaApertura(DateTime instante) {
    final proxima = proximaApertura(instante);
    if (proxima == null) return '';
    final c = enColombia(instante);
    final hoy = DateTime.utc(c.year, c.month, c.day);
    final dia = DateTime.utc(proxima.year, proxima.month, proxima.day);
    final diferencia = dia.difference(hoy).inDays;
    final cuando = switch (diferencia) {
      0 => 'hoy',
      1 => 'mañana',
      _ => 'el ${nombresDias[_diaSemana(proxima)]}',
    };
    return 'Abre $cuando a las ${hora(aperturaMin)}';
  }

  @override
  String toString() => '$textoDias · $textoHoras';

  @override
  bool operator ==(Object other) =>
      other is HorarioParqueadero &&
      other.aperturaMin == aperturaMin &&
      other.cierreMin == cierreMin &&
      other.dias.length == dias.length &&
      other.dias.containsAll(dias);

  @override
  int get hashCode =>
      Object.hash(aperturaMin, cierreMin, Object.hashAllUnordered(dias));
}
