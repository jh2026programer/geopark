import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/models/horario.dart';

/// Instante (UTC) para una hora de Colombia (UTC−5).
DateTime colombia(int y, int mes, int d, int h, [int min = 0]) =>
    DateTime.utc(y, mes, d, h + 5, min);

void main() {
  const h = HorarioParqueadero.porDefecto; // L-V 6:00-22:00
  // 5 de octubre de 2026 es lunes.

  test('abierto y cerrado según hora y día', () {
    expect(h.abiertoEn(colombia(2026, 10, 5, 6)), isTrue);
    expect(h.abiertoEn(colombia(2026, 10, 5, 21, 59)), isTrue);
    expect(h.abiertoEn(colombia(2026, 10, 5, 22)), isFalse);
    expect(h.abiertoEn(colombia(2026, 10, 5, 5, 59)), isFalse);
    expect(h.abiertoEn(colombia(2026, 10, 4, 12)), isFalse); // domingo
    expect(h.abiertoEn(colombia(2026, 10, 10, 12)), isFalse); // sábado
  });

  test('tiempo para cerrar y próxima apertura', () {
    expect(
      h.faltaParaCerrar(colombia(2026, 10, 5, 20, 30)),
      const Duration(minutes: 90),
    );
    expect(h.faltaParaCerrar(colombia(2026, 10, 5, 23)), isNull);
    expect(
      h.textoProximaApertura(colombia(2026, 10, 5, 23)),
      'Abre mañana a las 6:00 a. m.',
    );
    expect(
      h.textoProximaApertura(colombia(2026, 10, 5, 5)),
      'Abre hoy a las 6:00 a. m.',
    );
    expect(
      h.textoProximaApertura(colombia(2026, 10, 10, 12)), // sábado
      'Abre el lunes a las 6:00 a. m.',
    );
  });

  test('textos', () {
    expect(h.textoDias, 'Lunes a viernes');
    expect(h.textoHoras, '6:00 a. m. – 10:00 p. m.');
    expect(
      const HorarioParqueadero(
        aperturaMin: 0,
        cierreMin: 1440,
        dias: {0, 1, 2, 3, 4, 5, 6},
      ).textoDias,
      'Todos los días',
    );
    expect(
      const HorarioParqueadero(
        aperturaMin: 420,
        cierreMin: 1200,
        dias: {1, 2, 3, 4, 5, 6},
      ).textoDias,
      'Lunes a sábado',
    );
    expect(
      const HorarioParqueadero(
        aperturaMin: 420,
        cierreMin: 1200,
        dias: {1, 3, 5},
      ).textoDias,
      'Lunes, miércoles y viernes',
    );
    expect(HorarioParqueadero.hora(13 * 60 + 5), '1:05 p. m.');
    expect(HorarioParqueadero.hora(12 * 60), '12:00 p. m.');
  });

  test('ida y vuelta con Firebase', () {
    final otro = const HorarioParqueadero(
      aperturaMin: 390,
      cierreMin: 1290,
      dias: {1, 2, 3, 4, 5, 6},
    );
    expect(HorarioParqueadero.fromMap(otro.toMap()), otro);
    expect(HorarioParqueadero.fromMap(null), HorarioParqueadero.porDefecto);
    // Inválido (cierra antes de abrir): se usa el de por defecto.
    expect(
      HorarioParqueadero.fromMap({'aperturaMin': 800, 'cierreMin': 600}),
      HorarioParqueadero.porDefecto,
    );
  });
}
