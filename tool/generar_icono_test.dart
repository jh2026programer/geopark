// Genera el ícono de la app a partir de LogoGeoPark:
//   flutter test tool/generar_icono_test.dart
//   dart run flutter_launcher_icons
// Escribe assets/app_icon.png (completo), y assets/app_icon_frente.png (solo
// el pin) y assets/app_icon_fondo.png para el ícono adaptable de Android.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/widgets/logo_geopark.dart';

Future<void> _cargarIconosMaterial() async {
  // En las pruebas no se cargan las fuentes; se toma la de íconos del SDK.
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final archivo = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  final cargador = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.view(archivo.readAsBytesSync().buffer)));
  await cargador.load();
}

Future<void> _exportar(
  WidgetTester tester,
  Widget widget,
  String ruta,
  double tamano,
) async {
  final clave = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: clave,
          child: SizedBox.square(dimension: tamano, child: widget),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final borde =
        clave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final imagen = await borde.toImage(pixelRatio: 1024 / tamano);
    final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
    File(ruta).writeAsBytesSync(datos!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('genera el ícono', (tester) async {
    await tester.runAsync(_cargarIconosMaterial);
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;

    // Completo (Android antiguo): sin esquinas, el sistema las recorta.
    await _exportar(
      tester,
      const LogoGeoPark(tamano: 512, radio: 0),
      'assets/app_icon.png',
      512,
    );
    // Frente del ícono adaptable: el pin en la zona segura (66 % central).
    await _exportar(
      tester,
      const Padding(
        padding: EdgeInsets.all(512 * 0.22),
        child: LogoGeoPark(tamano: 512 * 0.56, conFondo: false),
      ),
      'assets/app_icon_frente.png',
      512,
    );
    // Fondo del ícono adaptable (el degradado verde).
    await _exportar(
      tester,
      Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [LogoGeoPark.verdeClaro, LogoGeoPark.verde],
          ),
        ),
      ),
      'assets/app_icon_fondo.png',
      512,
    );
  });
}
