import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/reporte_pdf.dart';
import '../theme/paleta.dart';
import '../utils/reporte.dart';

/// Vista previa del reporte en PDF, con botones para descargarlo o
/// compartirlo (WhatsApp, correo, Drive, "Guardar en el celular") e
/// imprimirlo.
class ReportePdfScreen extends StatelessWidget {
  const ReportePdfScreen({
    super.key,
    required this.reporte,
    required this.completo,
    this.nombres = const {},
  });

  final Reporte reporte;
  final bool completo;
  final Map<String, String> nombres;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final generado = DateTime.now();
    return Scaffold(
      backgroundColor: p.fondo,
      appBar: AppBar(
        title: Text(
          'Reporte en PDF',
          style: TextStyle(
            color: p.textoCabecera,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: PdfPreview(
        build: (formato) async => ReportePdf.generar(
          reporte: reporte,
          completo: completo,
          nombres: nombres,
          fuentes: await ReportePdf.cargarFuentes(),
          generado: generado,
          formato: formato,
        ),
        pdfFileName: ReportePdf.nombreArchivo(reporte, generado),
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
        scrollViewDecoration: BoxDecoration(color: p.fondo),
        loadingWidget: const CircularProgressIndicator(),
        actionBarTheme: PdfActionBarTheme(
          backgroundColor: p.cabecera,
          iconColor: p.textoCabecera,
        ),
      ),
    );
  }
}
