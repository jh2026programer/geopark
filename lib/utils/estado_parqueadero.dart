import '../models/espacio.dart';
import '../models/reserva.dart';
import '../models/suspension.dart';

/// Ocupación de un sótano en este momento.
class OcupacionSotano {
  const OcupacionSotano({
    required this.sotano,
    required this.disponibles,
    required this.reservados,
    required this.ocupados,
    required this.fueraDeServicio,
  });

  final int sotano;
  final int disponibles;
  final int reservados;
  final int ocupados;
  final int fueraDeServicio;

  /// Espacios que se pueden usar (sin los fuera de servicio).
  int get capacidad => disponibles + reservados + ocupados;
}

enum GravedadAlerta { atencion, informativa }

/// Algo que el super_admin debería revisar.
class AlertaParqueadero {
  const AlertaParqueadero(this.gravedad, this.titulo, this.detalle);

  final GravedadAlerta gravedad;
  final String titulo;
  final String detalle;
}

/// Estado del parqueadero para el Centro de control. Cálculo puro.
class EstadoParqueadero {
  EstadoParqueadero({
    required List<Espacio> espacios,
    required Map<String, Reserva> reservas,
    required Map<String, Suspension> suspensiones,
    required DateTime ahora,
  }) : _espacios = espacios,
       _reservas = reservas,
       _suspensiones = suspensiones,
       _ahora = ahora;

  final List<Espacio> _espacios;
  final Map<String, Reserva> _reservas;
  final Map<String, Suspension> _suspensiones;
  final DateTime _ahora;

  List<OcupacionSotano> get porSotano {
    final sotanos = _espacios.map((e) => e.sotano).toSet().toList()..sort();
    return [
      for (final s in sotanos)
        () {
          final del = _espacios.where((e) => e.sotano == s);
          final enServicio = del.where((e) => !e.fueraDeServicio);
          int contar(EstadoEspacio estado) =>
              enServicio.where((e) => e.estado == estado).length;
          return OcupacionSotano(
            sotano: s,
            disponibles: contar(EstadoEspacio.disponible),
            reservados: contar(EstadoEspacio.reservado),
            ocupados: contar(EstadoEspacio.ocupado),
            fueraDeServicio: del.where((e) => e.fueraDeServicio).length,
          );
        }(),
    ];
  }

  /// Espacios reservados u ocupados cuya reserva no existe o ya terminó
  /// (p. ej. la app se cerró a mitad de una reserva). Se arreglan con
  /// "Liberar" en Gestión → Espacios.
  List<Espacio> get inconsistentes => [
    for (final e in _espacios)
      if (e.estado != EstadoEspacio.disponible &&
          e.reservaId != null &&
          e.reservaId!.isNotEmpty &&
          !(_reservas[e.reservaId]?.estaVigente ?? false))
        e,
  ];

  /// Reservados cuyo plazo ya pasó y nadie ha liberado todavía.
  List<Espacio> get vencidosSinLiberar => [
    for (final e in _espacios)
      if (e.estado == EstadoEspacio.reservado &&
          e.expiraEn != null &&
          e.expiraEn!.isBefore(_ahora))
        e,
  ];

  List<Espacio> get fueraDeServicio =>
      _espacios.where((e) => e.fueraDeServicio).toList();

  List<Suspension> get suspensionesVigentes =>
      _suspensiones.values.where((s) => s.vigenteEn(_ahora)).toList();

  /// Suspensiones con fecha de fin en las próximas 24 horas.
  List<Suspension> get suspensionesPorVencer => [
    for (final s in suspensionesVigentes)
      if (!s.indefinida &&
          s.hasta != null &&
          s.hasta!.difference(_ahora) <= const Duration(hours: 24))
        s,
  ];

  static String _lista(Iterable<Espacio> espacios) {
    final codigos = espacios.map((e) => e.codigo).toList();
    return codigos.length <= 4
        ? codigos.join(', ')
        : '${codigos.take(4).join(', ')} y ${codigos.length - 4} más';
  }

  List<AlertaParqueadero> get alertas => [
    if (inconsistentes.isNotEmpty)
      AlertaParqueadero(
        GravedadAlerta.atencion,
        '${inconsistentes.length} espacio(s) bloqueado(s) sin reserva vigente',
        '${_lista(inconsistentes)}. Revísalos en Gestión → Espacios y usa '
            '"Liberar" si no hay moto.',
      ),
    if (vencidosSinLiberar.isNotEmpty)
      AlertaParqueadero(
        GravedadAlerta.atencion,
        '${vencidosSinLiberar.length} reserva(s) vencida(s) sin liberar',
        '${_lista(vencidosSinLiberar)}. Se liberan solas en segundos '
            'mientras el panel esté abierto.',
      ),
    if (fueraDeServicio.isNotEmpty)
      AlertaParqueadero(
        GravedadAlerta.informativa,
        '${fueraDeServicio.length} espacio(s) fuera de servicio',
        '${_lista(fueraDeServicio)}. No cuentan en la capacidad.',
      ),
    if (suspensionesPorVencer.isNotEmpty)
      AlertaParqueadero(
        GravedadAlerta.informativa,
        '${suspensionesPorVencer.length} suspensión(es) terminan en menos '
            'de 24 h',
        'Esas cuentas podrán volver a reservar pronto.',
      ),
  ];
}
