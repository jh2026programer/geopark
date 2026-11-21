// CP-03, CP-04 y CP-13 del F-DC-125: decisión de llegada a tiempo y
// estimación de respaldo cuando TomTom no responde.
import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/services/llegada_service.dart';
import 'package:latlong2/latlong.dart';

EstimacionLlegada _estimacion({
  required int lineaRectaMetros,
  required int segundos,
}) => EstimacionLlegada(
  origen: const LatLng(0, 0),
  distanciaMetros: lineaRectaMetros,
  distanciaLineaRectaMetros: lineaRectaMetros,
  tiempoSegundos: segundos,
  fuente: FuenteEstimacion.tomtom,
  calculadaEn: DateTime(2026),
);

void main() {
  const plazo = Duration(minutes: 10);

  test('CP-03 a 300 m o menos puede reservar aunque la ruta tarde más', () {
    expect(
      _estimacion(lineaRectaMetros: 250, segundos: 900).llegaEn(plazo),
      isTrue,
    );
    expect(
      _estimacion(lineaRectaMetros: 300, segundos: 900).llegaEn(plazo),
      isTrue,
    );
  });

  test('CP-04 con llegada mayor que el plazo no puede reservar', () {
    expect(
      _estimacion(lineaRectaMetros: 5000, segundos: 601).llegaEn(plazo),
      isFalse,
    );
    expect(
      _estimacion(lineaRectaMetros: 5000, segundos: 600).llegaEn(plazo),
      isTrue,
    );
  });

  testWidgets('CP-13 sin respuesta de TomTom estima en línea recta a 25 km/h', (
    tester,
  ) async {
    // En las pruebas Flutter bloquea internet, así que la consulta a TomTom
    // falla como si el servicio no respondiera.
    await tester.runAsync(() async {
      final lejos = await LlegadaService().estimarDesde(
        const LatLng(7.150830, -73.123216),
      );
      expect(lejos.fuente, FuenteEstimacion.respaldo);
      final esperado = lejos.distanciaLineaRectaMetros / (25 * 1000 / 3600);
      expect((lejos.tiempoSegundos - esperado).abs(), lessThan(2));

      final cerca = await LlegadaService().estimarDesde(
        const LatLng(7.10700, -73.12320),
      );
      expect(cerca.fuente, FuenteEstimacion.zonaDeLlegada);
      expect(cerca.tiempoSegundos, 60);
    });
  });
}
