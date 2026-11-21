// CP-10 del F-DC-125: el escáner rechaza códigos ajenos o alterados.
import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/utils/codigo_qr.dart';

void main() {
  test('CP-10 lee el QR propio y detecta uno alterado o ajeno', () {
    final valor = CodigoQrReserva.generar(
      reservaId: 'RES-1',
      espacioId: 'S1-007',
      horaInicio: '10:00',
      usuarioId: 'u1',
    );

    final qr = CodigoQrReserva.leer(valor)!;
    expect(qr.reservaId, 'RES-1');
    expect(qr.coincideCon(espacioId: 'S1-007', usuarioId: 'u1'), isTrue);

    final otroEspacio = CodigoQrReserva.leer(
      valor.replaceAll('S1-007', 'S2-001'),
    )!;
    expect(
      otroEspacio.coincideCon(espacioId: 'S1-007', usuarioId: 'u1'),
      isFalse,
    );

    final otroUsuario = CodigoQrReserva.leer(
      valor.replaceAll('UID:u1', 'UID:u9'),
    )!;
    expect(
      otroUsuario.coincideCon(espacioId: 'S1-007', usuarioId: 'u1'),
      isFalse,
    );

    expect(CodigoQrReserva.leer('https://otra-cosa.com'), isNull);
    expect(CodigoQrReserva.leer('GEOPARK|ENTRADA|ESP:S1-007'), isNull);
  });
}
