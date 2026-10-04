import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/models/reserva.dart';
import 'package:geopark/utils/reporte.dart';

final _ahora = DateTime(2026, 10, 3, 12);

Reserva _reserva(
  String id, {
  required DateTime creada,
  EstadoReserva estado = EstadoReserva.completada,
  int sotano = 1,
  String usuario = 'u1',
  DateTime? entrada,
  int? llegadaSeg,
  int? distancia,
  bool? conTrafico,
  String? entradaPor,
}) => Reserva(
  numeroReserva: id,
  usuarioId: usuario,
  espacioId: 'S$sotano-001',
  sotano: sotano,
  numero: 1,
  estado: estado,
  fecha: '',
  horaInicio: '',
  fechaReserva: creada,
  fechaExpiracion: creada.add(const Duration(minutes: 10)),
  horaEntrada: entrada,
  tiempoEstimadoLlegada: llegadaSeg,
  distanciaEstimada: distancia,
  llegadaConTrafico: conTrafico,
  entradaPor: entradaPor,
);

void main() {
  final hoy7 = DateTime(2026, 10, 3, 7);
  final reservas = [
    _reserva(
      'A',
      creada: hoy7,
      entrada: hoy7.add(const Duration(minutes: 6)),
      llegadaSeg: 300,
      distancia: 2000,
      conTrafico: true,
      entradaPor: 'adm1',
    ),
    _reserva(
      'B',
      creada: hoy7.add(const Duration(minutes: 20)),
      estado: EstadoReserva.expirada,
      llegadaSeg: 500,
      usuario: 'u2',
      sotano: 2,
      conTrafico: false,
    ),
    _reserva(
      'C',
      creada: DateTime(2026, 10, 2, 8),
      estado: EstadoReserva.cancelada,
      llegadaSeg: 100,
    ),
    _reserva('D', creada: hoy7, estado: EstadoReserva.activa),
    // Fuera de los últimos 7 días.
    _reserva('E', creada: DateTime(2026, 9, 20, 8)),
  ];

  test('filtra por periodo', () {
    expect(Reporte.calcular(reservas, PeriodoReporte.hoy, _ahora).total, 3);
    expect(Reporte.calcular(reservas, PeriodoReporte.semana, _ahora).total, 4);
    expect(Reporte.calcular(reservas, PeriodoReporte.mes, _ahora).total, 5);
  });

  test('conteos y tasas', () {
    final r = Reporte.calcular(reservas, PeriodoReporte.semana, _ahora);
    expect(r.completadas, 1);
    expect(r.vencidas, 1);
    expect(r.canceladas, 1);
    expect(r.activas, 1);
    expect(r.terminadas, 3);
    expect(r.tasaVencidas, closeTo(1 / 3, 1e-9));
    expect(r.tasaLlegada, closeTo(1 / 3, 1e-9));
  });

  test('por día, hora pico y sótano', () {
    final r = Reporte.calcular(reservas, PeriodoReporte.semana, _ahora);
    expect(r.porDia.length, 7);
    expect(r.porDia.last, (DateTime(2026, 10, 3), 3));
    expect(r.porDia[5], (DateTime(2026, 10, 2), 1));
    expect(r.horaPico, 7);
    expect(r.porSotano, {1: 3, 2: 1});
  });

  test('llegada y tráfico', () {
    final r = Reporte.calcular(reservas, PeriodoReporte.semana, _ahora);
    expect(r.llegadaEstimadaPromedio, closeTo(300, 1e-9));
    expect(r.llegadaRealPromedio, 360);
    expect(r.distanciaPromedio, 2000);
    expect(r.proporcionConTrafico, 0.5);
    final rangos = r.vencidasPorLlegada;
    expect(rangos[0].total, 1); // C (100 s)
    expect(rangos[1].total, 1); // A (300 s)
    expect(rangos[2].total, 1); // B (500 s)
    expect(rangos[2].vencidas, 1);
  });

  test('rankings', () {
    final r = Reporte.calcular(reservas, PeriodoReporte.semana, _ahora);
    expect(r.masVencidas(), [('u2', 1)]);
    expect(r.validacionesPorAdmin(), [('adm1', 1)]);
  });

  test('sin reservas no divide por cero', () {
    final r = Reporte.calcular(const [], PeriodoReporte.hoy, _ahora);
    expect(r.tasaVencidas, 0);
    expect(r.horaPico, isNull);
    expect(r.llegadaRealPromedio, isNull);
  });
}
