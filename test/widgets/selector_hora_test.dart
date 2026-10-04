import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/widgets/ajuste_horario.dart';

/// El selector de hora del horario mostraba un error de diseño en un Huawei
/// Mate 9 (pantalla pequeña, letra grande) al pasar al modo de escribir.
void main() {
  // Mate 9: 1080 × 1920 px a densidad 3 → 360 × 640 puntos.
  const tamanos = {'vertical': Size(360, 640), 'horizontal': Size(640, 360)};

  // El error salía en el modo de escribir con el teclado abierto (≥ 380
  // puntos de alto en esa pantalla). Con solo el reloj no hay teclado, pero
  // se prueba igual por si quedara algo abierto.
  for (final MapEntry(key: orientacion, value: tamano) in tamanos.entries) {
    for (final (escala, teclado) in [
      (1.0, 0.0),
      (1.3, 0.0),
      (2.0, 0.0),
      (1.3, 420.0),
    ]) {
      // Un teclado de 420 puntos no cabe en horizontal (360 de alto).
      if (teclado > 0 && orientacion == 'horizontal') continue;
      final conTeclado = teclado > 0 ? ' y teclado abierto' : '';
      testWidgets('cabe en $orientacion con letra ×$escala$conTeclado', (
        tester,
      ) async {
        tester.view.physicalSize = tamano * 3;
        tester.view.devicePixelRatio = 3;
        tester.view.viewInsets = FakeViewPadding(bottom: teclado * 3);
        addTearDown(tester.view.reset);

        TimeOfDay? elegida;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, hijo) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(escala)),
              child: hijo!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async => elegida = await mostrarSelectorHora(
                    context,
                    titulo: 'Hora de apertura',
                    inicial: const TimeOfDay(hour: 6, minute: 0),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('abrir'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Con el teclado encima los botones quedan tapados: basta con que no
        // haya error de diseño.
        if (teclado > 0) return;
        expect(find.text('Hora de apertura'), findsOneWidget);
        // Sin el botón del teclado (modo de escribir la hora).
        expect(find.byIcon(Icons.keyboard_outlined), findsNothing);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(elegida, const TimeOfDay(hour: 6, minute: 0));
      });
    }
  }
}
