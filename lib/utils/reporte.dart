import '../models/reserva.dart';

/// Periodos de los reportes.
enum PeriodoReporte {
  hoy('Hoy', 1),
  semana('7 días', 7),
  mes('30 días', 30);

  const PeriodoReporte(this.etiqueta, this.dias);

  final String etiqueta;
  final int dias;

  /// Desde la medianoche del primer día del periodo (hora local).
  DateTime desde(DateTime ahora) {
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    return hoy.subtract(Duration(days: dias - 1));
  }
}

/// Grupo de reservas según el tiempo estimado de llegada al reservar, para
/// ver si quienes reservan desde más lejos dejan vencer más.
class RangoLlegada {
  const RangoLlegada(this.etiqueta, this.total, this.vencidas);

  final String etiqueta;
  final int total;
  final int vencidas;

  double get tasaVencidas => total == 0 ? 0 : vencidas / total;
}

/// Indicadores calculados a partir de las reservas de un periodo. Cálculo
/// puro (sin Firebase) para poder probarlo.
class Reporte {
  Reporte._({
    required this.periodo,
    required this.desde,
    required this.reservas,
  });

  /// Reservas creadas dentro del periodo.
  factory Reporte.calcular(
    Iterable<Reserva> todas,
    PeriodoReporte periodo,
    DateTime ahora,
  ) {
    final desde = periodo.desde(ahora);
    return Reporte._(
      periodo: periodo,
      desde: desde,
      reservas: [
        for (final r in todas)
          if (!r.fechaReserva.toLocal().isBefore(desde)) r,
      ],
    );
  }

  final PeriodoReporte periodo;
  final DateTime desde;
  final List<Reserva> reservas;

  int _contar(EstadoReserva e) => reservas.where((r) => r.estado == e).length;

  int get total => reservas.length;
  int get completadas => _contar(EstadoReserva.completada);
  int get enCurso => _contar(EstadoReserva.enCurso);
  int get activas => _contar(EstadoReserva.activa);
  int get vencidas => _contar(EstadoReserva.expirada);
  int get canceladasUsuario => _contar(EstadoReserva.cancelada);
  int get canceladasAdmin => _contar(EstadoReserva.canceladaAdmin);
  int get canceladas => canceladasUsuario + canceladasAdmin;

  /// Reservas que ya terminaron (sin contar las activas o en curso).
  int get terminadas => total - activas - enCurso;

  /// Proporción de reservas terminadas que vencieron sin llegar.
  double get tasaVencidas => terminadas == 0 ? 0 : vencidas / terminadas;

  /// Proporción de reservas terminadas en las que la persona sí entró.
  double get tasaLlegada => terminadas == 0
      ? 0
      : reservas.where((r) => !r.estaVigente && r.horaEntrada != null).length /
            terminadas;

  /// Reservas creadas por día del periodo (del más antiguo al más reciente).
  List<(DateTime, int)> get porDia {
    final conteo = <DateTime, int>{
      for (var i = 0; i < periodo.dias; i++) desde.add(Duration(days: i)): 0,
    };
    for (final r in reservas) {
      final f = r.fechaReserva.toLocal();
      final dia = DateTime(f.year, f.month, f.day);
      if (conteo.containsKey(dia)) conteo[dia] = conteo[dia]! + 1;
    }
    return [for (final e in conteo.entries) (e.key, e.value)];
  }

  /// Entradas al parqueadero por hora del día (0–23).
  List<int> get entradasPorHora {
    final horas = List<int>.filled(24, 0);
    for (final r in reservas) {
      final e = r.horaEntrada;
      if (e != null) horas[e.toLocal().hour]++;
    }
    return horas;
  }

  /// Hora con más entradas (`null` si no hubo entradas).
  int? get horaPico {
    final horas = entradasPorHora;
    var mejor = -1;
    for (var h = 0; h < 24; h++) {
      if (horas[h] > 0 && (mejor < 0 || horas[h] > horas[mejor])) mejor = h;
    }
    return mejor < 0 ? null : mejor;
  }

  /// Reservas por sótano.
  Map<int, int> get porSotano {
    final conteo = <int, int>{};
    for (final r in reservas) {
      conteo[r.sotano] = (conteo[r.sotano] ?? 0) + 1;
    }
    return Map.fromEntries(
      conteo.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  static double? _promedio(Iterable<num> valores) {
    final lista = valores.toList();
    if (lista.isEmpty) return null;
    return lista.fold<num>(0, (a, b) => a + b) / lista.length;
  }

  /// Tiempo de llegada estimado al reservar (segundos, promedio).
  double? get llegadaEstimadaPromedio =>
      _promedio(reservas.map((r) => r.tiempoEstimadoLlegada).whereType<int>());

  /// Tiempo real desde que reservó hasta que entró (segundos, promedio).
  double? get llegadaRealPromedio => _promedio([
    for (final r in reservas)
      if (r.horaEntrada != null)
        r.horaEntrada!.difference(r.fechaReserva).inSeconds.clamp(0, 86400),
  ]);

  /// Distancia por calles al reservar (metros, promedio).
  double? get distanciaPromedio =>
      _promedio(reservas.map((r) => r.distanciaEstimada).whereType<int>());

  /// Proporción de estimaciones que consideraron el tráfico (TomTom).
  double? get proporcionConTrafico {
    final conDato = reservas.where((r) => r.llegadaConTrafico != null);
    if (conDato.isEmpty) return null;
    return conDato.where((r) => r.llegadaConTrafico!).length / conDato.length;
  }

  /// Vencidas según qué tan lejos (en tiempo) estaba al reservar.
  List<RangoLlegada> get vencidasPorLlegada {
    RangoLlegada rango(String etiqueta, bool Function(int s) dentro) {
      final grupo = reservas.where(
        (r) =>
            r.tiempoEstimadoLlegada != null &&
            dentro(r.tiempoEstimadoLlegada!) &&
            r.estado != EstadoReserva.activa &&
            r.estado != EstadoReserva.enCurso,
      );
      return RangoLlegada(
        etiqueta,
        grupo.length,
        grupo.where((r) => r.estado == EstadoReserva.expirada).length,
      );
    }

    return [
      rango('Menos de 3 min', (s) => s < 180),
      rango('De 3 a 6 min', (s) => s >= 180 && s < 360),
      rango('6 min o más', (s) => s >= 360),
    ];
  }

  /// Cuentas con más reservas vencidas (uid, cantidad), de mayor a menor.
  List<(String, int)> masVencidas([int limite = 5]) => _ranking(
    reservas
        .where((r) => r.estado == EstadoReserva.expirada)
        .map((r) => r.usuarioId),
    limite,
  );

  /// Entradas y salidas validadas por cada admin (uid, cantidad).
  List<(String, int)> validacionesPorAdmin([int limite = 10]) => _ranking([
    ...reservas.map((r) => r.entradaPor).whereType<String>(),
    ...reservas.map((r) => r.salidaPor).whereType<String>(),
  ], limite);

  static List<(String, int)> _ranking(Iterable<String> ids, int limite) {
    final conteo = <String, int>{};
    for (final id in ids) {
      if (id.isNotEmpty) conteo[id] = (conteo[id] ?? 0) + 1;
    }
    final lista = conteo.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in lista.take(limite)) (e.key, e.value)];
  }
}
