import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/services/avisos_reserva.dart';

void main() {
  final creada = DateTime.utc(2026, 10, 5, 12);

  test('avisa 2 minutos antes en reservas normales', () {
    final vence = creada.add(const Duration(minutes: 10));
    expect(
      AvisosReserva.momentoDelAviso(creada: creada, vence: vence),
      vence.subtract(const Duration(minutes: 2)),
    );
  });

  test('en reservas cortas avisa a la mitad', () {
    final vence = creada.add(const Duration(minutes: 3));
    expect(
      AvisosReserva.momentoDelAviso(creada: creada, vence: vence),
      creada.add(const Duration(seconds: 90)),
    );
  });
}
