import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/theme/paleta.dart';
import 'package:geopark/theme/tema.dart';
import 'package:geopark/widgets/selector_tema.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TemaApp.modo.value = ThemeMode.system;
  });

  Widget app() => ValueListenableBuilder<ThemeMode>(
    valueListenable: TemaApp.modo,
    builder: (context, modo, _) => MaterialApp(
      theme: TemaApp.claro(),
      darkTheme: TemaApp.oscuro(),
      themeMode: modo,
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: [
              const SelectorTema(),
              Text(context.paleta.esOscura ? 'oscura' : 'clara'),
            ],
          ),
        ),
      ),
    ),
  );

  testWidgets('elegir Oscuro y Claro cambia la paleta y se guarda', (
    tester,
  ) async {
    await tester.pumpWidget(app());

    await tester.tap(find.text('Oscuro'));
    await tester.pumpAndSettle();
    expect(TemaApp.modo.value, ThemeMode.dark);
    expect(find.text('oscura'), findsOneWidget);

    await tester.tap(find.text('Claro'));
    await tester.pumpAndSettle();
    expect(TemaApp.modo.value, ThemeMode.light);
    expect(find.text('clara'), findsOneWidget);

    final guardado = (await SharedPreferences.getInstance()).getString('tema');
    expect(guardado, 'light');
  });

  testWidgets('la elección guardada se carga al iniciar', (tester) async {
    SharedPreferences.setMockInitialValues({'tema': 'dark'});
    await TemaApp.cargar();
    expect(TemaApp.modo.value, ThemeMode.dark);
  });
}
