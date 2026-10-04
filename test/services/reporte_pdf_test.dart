import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/services/reporte_pdf.dart';
import 'package:geopark/utils/reporte.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../tool/datos_ejemplo.dart';

pw.Font _fuente(String archivo) => pw.Font.ttf(
  ByteData.view(
    Uint8List.fromList(File('assets/fonts/$archivo').readAsBytesSync()).buffer,
  ),
);

void main() {
  final fuentes = (
    _fuente('Roboto-Regular.ttf'),
    _fuente('Roboto-Medium.ttf'),
    _fuente('Roboto-Bold.ttf'),
  );
  final datos = DatosEjemplo();
  final nombres = {for (final u in datos.usuarios) u.id: u.nombreCorto};

  for (final periodo in PeriodoReporte.values) {
    test('genera el PDF (${periodo.etiqueta})', () async {
      final reporte = Reporte.calcular(datos.reservas, periodo, DateTime.now());
      final bytes = await ReportePdf.generar(
        reporte: reporte,
        completo: true,
        fuentes: fuentes,
        nombres: nombres,
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      // Para revisarlo a mano: GEOPARK_PDF=carpeta flutter test ...
      final carpeta = Platform.environment['GEOPARK_PDF'];
      if (carpeta != null) {
        File(
          '$carpeta/${ReportePdf.nombreArchivo(reporte, DateTime.now())}',
        ).writeAsBytesSync(bytes);
      }
    });
  }

  test('sin reservas también genera el PDF', () async {
    final reporte = Reporte.calcular(
      const [],
      PeriodoReporte.hoy,
      DateTime.now(),
    );
    final bytes = await ReportePdf.generar(
      reporte: reporte,
      completo: false,
      fuentes: fuentes,
    );
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
