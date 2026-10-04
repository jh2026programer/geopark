import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/models/espacio.dart';
import 'package:geopark/models/reserva.dart';
import 'package:geopark/models/suspension.dart';
import 'package:geopark/utils/estado_parqueadero.dart';

final _ahora = DateTime(2026, 10, 3, 12);

Espacio _espacio(
  int sotano,
  int numero, {
  EstadoEspacio estado = EstadoEspacio.disponible,
  String? reservaId,
  DateTime? expiraEn,
  bool fuera = false,
}) => Espacio(
  id: Espacio.idPara(sotano, numero),
  sotano: sotano,
  numero: numero,
  estado: estado,
  reservaId: reservaId,
  expiraEn: expiraEn,
  fueraDeServicio: fuera,
);

Reserva _reserva(String id, EstadoReserva estado) => Reserva(
  numeroReserva: id,
  usuarioId: 'u',
  espacioId: 'S1-001',
  sotano: 1,
  numero: 1,
  estado: estado,
  fecha: '',
  horaInicio: '',
  fechaReserva: _ahora,
  fechaExpiracion: _ahora,
);

void main() {
  final espacios = [
    _espacio(1, 1),
    _espacio(
      1,
      2,
      estado: EstadoEspacio.reservado,
      reservaId: 'R1',
      expiraEn: _ahora.add(const Duration(minutes: 5)),
    ),
    _espacio(1, 3, estado: EstadoEspacio.ocupado, reservaId: 'R2'),
    // Reservado con una reserva que ya terminó: inconsistente.
    _espacio(
      1,
      4,
      estado: EstadoEspacio.reservado,
      reservaId: 'R3',
      expiraEn: _ahora.add(const Duration(minutes: 5)),
    ),
    // Reservado, vencido y sin liberar.
    _espacio(
      2,
      1,
      estado: EstadoEspacio.reservado,
      reservaId: 'R4',
      expiraEn: _ahora.subtract(const Duration(minutes: 1)),
    ),
    _espacio(2, 2, fuera: true),
    // Moto sin reserva (override "Marcar ocupado"): no es inconsistente.
    _espacio(2, 3, estado: EstadoEspacio.ocupado),
  ];
  final reservas = {
    'R1': _reserva('R1', EstadoReserva.activa),
    'R2': _reserva('R2', EstadoReserva.enCurso),
    'R3': _reserva('R3', EstadoReserva.cancelada),
    'R4': _reserva('R4', EstadoReserva.activa),
  };
  final suspensiones = {
    'a': Suspension(
      uid: 'a',
      motivo: 'x',
      por: 's',
      indefinida: false,
      hasta: _ahora.add(const Duration(hours: 3)),
    ),
    'b': Suspension(uid: 'b', motivo: 'x', por: 's', indefinida: true),
    'c': Suspension(
      uid: 'c',
      motivo: 'x',
      por: 's',
      indefinida: false,
      hasta: _ahora.subtract(const Duration(hours: 1)),
    ),
  };
  final estado = EstadoParqueadero(
    espacios: espacios,
    reservas: reservas,
    suspensiones: suspensiones,
    ahora: _ahora,
  );

  test('ocupación por sótano', () {
    final s = estado.porSotano;
    expect(s.length, 2);
    expect(s[0].disponibles, 1);
    expect(s[0].reservados, 2);
    expect(s[0].ocupados, 1);
    expect(s[0].capacidad, 4);
    expect(s[1].fueraDeServicio, 1);
    expect(s[1].capacidad, 2);
  });

  test('detecta inconsistencias y vencidos', () {
    expect(estado.inconsistentes.map((e) => e.codigo), ['S1-004']);
    expect(estado.vencidosSinLiberar.map((e) => e.codigo), ['S2-001']);
    expect(estado.fueraDeServicio.map((e) => e.codigo), ['S2-002']);
  });

  test('suspensiones vigentes y por vencer', () {
    expect(estado.suspensionesVigentes.map((s) => s.uid).toSet(), {'a', 'b'});
    expect(estado.suspensionesPorVencer.map((s) => s.uid), ['a']);
  });

  test('alertas', () {
    final alertas = estado.alertas;
    expect(alertas.length, 4);
    expect(alertas.first.gravedad, GravedadAlerta.atencion);
    expect(alertas.first.detalle, contains('S1-004'));
  });

  test('sin problemas no hay alertas', () {
    final limpio = EstadoParqueadero(
      espacios: [_espacio(1, 1)],
      reservas: const {},
      suspensiones: const {},
      ahora: _ahora,
    );
    expect(limpio.alertas, isEmpty);
  });
}
