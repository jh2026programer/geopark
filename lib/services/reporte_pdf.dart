import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../config/app_info.dart';
import '../utils/reporte.dart';

/// Genera el reporte del parqueadero en PDF (para descargar, compartir o
/// imprimir). Siempre en colores claros (pensado para imprimir), con la
/// identidad de la UTS.
class ReportePdf {
  ReportePdf._();

  static final _verde = PdfColor.fromHex('#3A7D10');
  static final _verdeClaro = PdfColor.fromHex('#A9D46F');
  static final _verdeFondo = PdfColor.fromHex('#EEF6E3');
  static final _fondoTarjeta = PdfColor.fromHex('#F6F8F3');
  static final _borde = PdfColor.fromHex('#DCE5D1');
  static final _texto = PdfColor.fromHex('#17240F');
  static final _secundario = PdfColor.fromHex('#4F6644');
  static final _tenue = PdfColor.fromHex('#7A8B6E');
  static final _rojo = PdfColor.fromHex('#C62828');
  static final _ambar = PdfColor.fromHex('#B45309');

  static const _meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  /// Fuentes incluidas en la app (tildes y ñ sin internet).
  static Future<(pw.Font, pw.Font, pw.Font)> cargarFuentes() async => (
    pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf')),
    pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Medium.ttf')),
    pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );

  static String nombreArchivo(Reporte r, DateTime generado) {
    final periodo = switch (r.periodo) {
      PeriodoReporte.hoy => 'hoy',
      PeriodoReporte.semana => '7-dias',
      PeriodoReporte.mes => '30-dias',
    };
    final f = generado;
    return 'GeoPark-reporte-$periodo-${f.year}-${_dos(f.month)}-${_dos(f.day)}.pdf';
  }

  static Future<Uint8List> generar({
    required Reporte reporte,
    required bool completo,
    required (pw.Font, pw.Font, pw.Font) fuentes,
    Map<String, String> nombres = const {},
    DateTime? generado,
    PdfPageFormat formato = PdfPageFormat.a4,
  }) {
    final (normal, media, negrita) = fuentes;
    final ahora = generado ?? DateTime.now();
    final doc = pw.Document(
      title: 'GeoPark - Reporte del parqueadero',
      author: AppInfo.nombreApp,
      theme: pw.ThemeData.withFont(base: normal, bold: negrita),
    );
    final r = reporte;

    doc.addPage(
      pw.MultiPage(
        pageFormat: formato,
        margin: const pw.EdgeInsets.fromLTRB(36, 30, 36, 34),
        header: (ctx) => ctx.pageNumber == 1
            ? _portada(r, ahora, negrita, media)
            : _encabezado(r),
        footer: _pie,
        // Cada título va junto a su contenido: una sección completa pasa a
        // la página siguiente si no cabe (no queda un título suelto).
        build: (ctx) => [
          _seccion('Resumen', [
            _indicadores(r, negrita),
            pw.SizedBox(height: 10),
            _lecturaRapida(r, media),
          ]),
          if (r.total > 0) ...[
            if (r.periodo != PeriodoReporte.hoy)
              _seccion('Reservas por día', [
                _barras(
                  [for (final (_, n) in r.porDia) n],
                  [
                    for (final (d, _) in r.porDia)
                      r.periodo == PeriodoReporte.semana
                          ? '${d.day}/${d.month}'
                          : (d.day % 5 == 0 || d == r.porDia.first.$1
                                ? '${d.day}/${d.month}'
                                : ''),
                  ],
                ),
              ]),
            _seccion('Entradas por hora', [
              _barras(
                r.entradasPorHora.sublist(6, 22),
                [for (var h = 6; h < 22; h++) '$h'],
                resaltar: r.horaPico == null ? null : r.horaPico! - 6,
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                r.horaPico == null
                    ? 'Aún no hay entradas registradas en este periodo.'
                    : 'Hora pico: ${_hora(r.horaPico!)} '
                          '(${r.entradasPorHora[r.horaPico!]} entradas).',
                style: pw.TextStyle(color: _secundario, fontSize: 9),
              ),
            ]),
            _seccion('Uso por sótano', [_usoSotanos(r)]),
            _seccion('Llegada y tráfico', [_llegada(r, media)]),
            if (completo) ...[
              _seccion('Cuentas con más reservas vencidas', [
                _tablaRanking(
                  r.masVencidas(),
                  nombres,
                  'Reservas vencidas',
                  'Nadie dejó vencer reservas en este periodo.',
                ),
              ]),
              _seccion('Validaciones por admin', [
                _tablaRanking(
                  r.validacionesPorAdmin(),
                  nombres,
                  'Entradas y salidas',
                  'Sin entradas ni salidas registradas con admin en este '
                      'periodo.',
                ),
              ]),
            ],
          ],
          _seccion('Definiciones', [_definiciones()]),
        ],
      ),
    );
    return doc.save();
  }

  // ---- Encabezados y pie ---------------------------------------------------

  static pw.Widget _portada(
    Reporte r,
    DateTime ahora,
    pw.Font negrita,
    pw.Font media,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: pw.BoxDecoration(
        gradient: pw.LinearGradient(
          colors: [_verde, PdfColor.fromHex('#5E9E24')],
          begin: pw.Alignment.topLeft,
          end: pw.Alignment.bottomRight,
        ),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 42,
            height: 42,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Text(
              'P',
              style: pw.TextStyle(font: negrita, fontSize: 24, color: _verde),
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'GeoPark',
                  style: pw.TextStyle(
                    font: negrita,
                    fontSize: 20,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'Reporte del parqueadero de motocicletas',
                  style: pw.TextStyle(
                    font: media,
                    fontSize: 11,
                    color: _verdeFondo,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _verdeClaro,
                    borderRadius: pw.BorderRadius.circular(7),
                  ),
                  child: pw.Text(
                    _textoPeriodo(r, ahora),
                    style: pw.TextStyle(
                      font: media,
                      fontSize: 9,
                      color: _texto,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.SizedBox(
                width: 170,
                child: pw.Text(
                  AppInfo.institucion,
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    font: media,
                    fontSize: 8.5,
                    color: PdfColors.white,
                  ),
                ),
              ),
              pw.Text(
                AppInfo.sede,
                style: pw.TextStyle(fontSize: 8, color: _verdeFondo),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                'Generado: ${_fechaHora(ahora)}',
                style: pw.TextStyle(fontSize: 8, color: _verdeFondo),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _encabezado(Reporte r) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 10),
    padding: const pw.EdgeInsets.only(bottom: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _verdeClaro, width: 1.5)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'GeoPark · Reporte del parqueadero',
          style: pw.TextStyle(color: _verde, fontSize: 9),
        ),
        pw.Text(
          r.periodo.etiqueta,
          style: pw.TextStyle(color: _tenue, fontSize: 9),
        ),
      ],
    ),
  );

  static pw.Widget _pie(pw.Context ctx) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 8),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          '${AppInfo.nombreApp} · ${AppInfo.siglas} · Proyecto académico',
          style: pw.TextStyle(color: _tenue, fontSize: 8),
        ),
        pw.Text(
          'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
          style: pw.TextStyle(color: _tenue, fontSize: 8),
        ),
      ],
    ),
  );

  // ---- Secciones -----------------------------------------------------------

  static pw.Widget _seccion(String titulo, List<pw.Widget> contenido) =>
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [_titulo(titulo), ...contenido],
      );

  static pw.Widget _titulo(String texto) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Row(
      children: [
        pw.Container(width: 4, height: 13, color: _verde),
        pw.SizedBox(width: 6),
        pw.Text(
          texto,
          style: pw.TextStyle(
            fontSize: 12.5,
            fontWeight: pw.FontWeight.bold,
            color: _texto,
          ),
        ),
      ],
    ),
  );

  static pw.Widget _indicadores(Reporte r, pw.Font negrita) {
    pw.Widget tarjeta(String valor, String texto, PdfColor color) =>
        pw.Expanded(
          child: pw.Container(
            margin: const pw.EdgeInsets.symmetric(horizontal: 3),
            padding: const pw.EdgeInsets.fromLTRB(10, 8, 8, 8),
            decoration: pw.BoxDecoration(
              color: _fondoTarjeta,
              border: pw.Border(left: pw.BorderSide(color: color, width: 3)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  valor,
                  style: pw.TextStyle(
                    font: negrita,
                    fontSize: 18,
                    color: color,
                  ),
                ),
                pw.Text(
                  texto,
                  style: pw.TextStyle(fontSize: 8.5, color: _secundario),
                ),
              ],
            ),
          ),
        );
    return pw.Column(
      children: [
        pw.Row(
          children: [
            tarjeta('${r.total}', 'Reservas', _verde),
            tarjeta('${r.completadas}', 'Completadas', _verde),
            tarjeta(
              '${r.vencidas}',
              'Vencidas (${_pct(r.tasaVencidas)})',
              _rojo,
            ),
            tarjeta('${r.canceladas}', 'Canceladas', _ambar),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Row(
          children: [
            tarjeta(_pct(r.tasaLlegada), 'Llegaron a tiempo', _verde),
            tarjeta(
              '${r.activas + r.enCurso}',
              'Activas o en curso',
              _secundario,
            ),
            tarjeta(
              r.horaPico == null ? '-' : _hora(r.horaPico!),
              'Hora pico',
              _secundario,
            ),
            tarjeta(
              _minutos(r.llegadaRealPromedio),
              'Llegada real promedio',
              _secundario,
            ),
          ],
        ),
      ],
    );
  }

  /// Conclusiones automáticas a partir de los datos.
  static pw.Widget _lecturaRapida(Reporte r, pw.Font media) {
    final puntos = <String>[];
    if (r.total == 0) {
      puntos.add('No hubo reservas en este periodo.');
    } else {
      puntos.add(
        'Se hicieron ${r.total} reservas; ${_pct(r.tasaLlegada)} de las '
        'terminadas llegaron a validar su QR y ${_pct(r.tasaVencidas)} venció.',
      );
      if (r.horaPico != null) {
        puntos.add(
          'La mayor afluencia fue a las ${_hora(r.horaPico!)}: conviene '
          'reforzar la atención en la entrada a esa hora.',
        );
      }
      final rangos = r.vencidasPorLlegada;
      final cerca = rangos.first;
      final lejos = rangos.last;
      if (cerca.total > 0 && lejos.total > 0 && cerca.tasaVencidas > 0) {
        final veces = lejos.tasaVencidas / cerca.tasaVencidas;
        if (veces >= 1.5) {
          puntos.add(
            'Quienes reservan a 6 minutos o más vencen '
            '${veces.toStringAsFixed(1).replaceAll('.', ',')} veces más que '
            'quienes están a menos de 3 minutos: el tiempo de llegada con '
            'tráfico es un buen indicador para el requisito de llegada.',
          );
        }
      }
      final estimada = r.llegadaEstimadaPromedio;
      final real = r.llegadaRealPromedio;
      if (estimada != null && real != null && estimada > 0) {
        final dif = (real - estimada) / estimada;
        puntos.add(
          dif.abs() < 0.1
              ? 'El tiempo real de llegada es muy parecido al estimado '
                    '(${_minutos(real)} frente a ${_minutos(estimada)}).'
              : 'El tiempo real de llegada fue ${_pct(dif.abs())} '
                    '${dif > 0 ? 'mayor' : 'menor'} que el estimado '
                    '(${_minutos(real)} frente a ${_minutos(estimada)}).',
        );
      }
    }
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _verdeFondo,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Lectura rápida',
            style: pw.TextStyle(font: media, fontSize: 10, color: _verde),
          ),
          pw.SizedBox(height: 4),
          for (final p in puntos)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '•  ',
                    style: pw.TextStyle(color: _verde, fontSize: 9.5),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      p,
                      style: pw.TextStyle(color: _texto, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _barras(
    List<int> valores,
    List<String> etiquetas, {
    int? resaltar,
    double alto = 90,
  }) {
    final maximo = valores.fold<int>(0, (a, b) => b > a ? b : a);
    return pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(8, 8, 8, 4),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _borde),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < valores.length; i++)
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text(
                      valores[i] > 0 ? '${valores[i]}' : '',
                      style: pw.TextStyle(fontSize: 6, color: _secundario),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Container(
                      height: maximo == 0
                          ? 1
                          : (alto * valores[i] / maximo).clamp(1, alto),
                      color: i == resaltar
                          ? _verde
                          : (valores[i] == 0 ? _borde : _verdeClaro),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      etiquetas[i],
                      style: pw.TextStyle(fontSize: 6, color: _tenue),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _barraHorizontal(
    String etiqueta,
    String valor,
    double proporcion,
    PdfColor color,
  ) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Text(
            etiqueta,
            style: pw.TextStyle(fontSize: 9, color: _secundario),
          ),
        ),
        pw.Expanded(
          child: pw.Stack(
            children: [
              pw.Container(height: 8, color: _fondoTarjeta),
              pw.Row(
                children: [
                  if (proporcion > 0)
                    pw.Expanded(
                      flex: (proporcion.clamp(0, 1) * 1000).round(),
                      child: pw.Container(height: 8, color: color),
                    ),
                  if (proporcion < 1)
                    pw.Expanded(
                      flex: ((1 - proporcion.clamp(0, 1)) * 1000).round(),
                      child: pw.SizedBox(height: 8),
                    ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(
          width: 110,
          child: pw.Text(
            valor,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: 9,
              color: _texto,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );

  static pw.Widget _usoSotanos(Reporte r) {
    final sotanos = r.porSotano;
    final maximo = sotanos.values.fold<int>(0, (a, b) => b > a ? b : a);
    return pw.Column(
      children: [
        for (final e in sotanos.entries)
          _barraHorizontal(
            'Sótano ${e.key}',
            '${e.value} reservas (${_pct(r.total == 0 ? 0 : e.value / r.total)})',
            maximo == 0 ? 0 : e.value / maximo,
            _verde,
          ),
      ],
    );
  }

  static pw.Widget _llegada(Reporte r, pw.Font media) {
    pw.TableRow fila(String a, String b) => pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          child: pw.Text(
            a,
            style: pw.TextStyle(fontSize: 9, color: _secundario),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          child: pw.Text(
            b,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: 9,
              color: _texto,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
    final rangos = r.vencidasPorLlegada;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Table(
          border: pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _borde, width: 0.6),
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(1),
          },
          children: [
            fila(
              'Llegada estimada al reservar (promedio)',
              _minutos(r.llegadaEstimadaPromedio),
            ),
            fila(
              'Llegada real hasta la entrada (promedio)',
              _minutos(r.llegadaRealPromedio),
            ),
            fila('Distancia por calles (promedio)', _km(r.distanciaPromedio)),
            if (r.proporcionConTrafico != null)
              fila(
                'Estimaciones con tráfico (TomTom)',
                _pct(r.proporcionConTrafico!),
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          'Reservas vencidas según qué tan lejos estaban al reservar',
          style: pw.TextStyle(font: media, fontSize: 9.5, color: _texto),
        ),
        pw.SizedBox(height: 3),
        if (rangos.every((x) => x.total == 0))
          pw.Text(
            'Sin datos suficientes todavía.',
            style: pw.TextStyle(fontSize: 9, color: _tenue),
          ),
        for (final rango in rangos)
          if (rango.total > 0)
            _barraHorizontal(
              '${rango.etiqueta} (${rango.total})',
              '${rango.vencidas} vencidas (${_pct(rango.tasaVencidas)})',
              rango.tasaVencidas,
              _rojo,
            ),
      ],
    );
  }

  static pw.Widget _tablaRanking(
    List<(String, int)> filas,
    Map<String, String> nombres,
    String columna,
    String vacio,
  ) {
    if (filas.isEmpty) {
      return pw.Text(vacio, style: pw.TextStyle(fontSize: 9, color: _tenue));
    }
    pw.Widget celda(
      String t, {
      bool encabezado = false,
      bool derecha = false,
    }) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      child: pw.Text(
        t,
        textAlign: derecha ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 9,
          color: encabezado ? PdfColors.white : _texto,
          fontWeight: encabezado ? pw.FontWeight.bold : null,
        ),
      ),
    );
    return pw.Table(
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _borde, width: 0.6),
      ),
      columnWidths: const {
        0: pw.FixedColumnWidth(24),
        1: pw.FlexColumnWidth(3),
        2: pw.FlexColumnWidth(1.4),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: _verde),
          children: [
            celda('#', encabezado: true),
            celda('Cuenta', encabezado: true),
            celda(columna, encabezado: true, derecha: true),
          ],
        ),
        for (final (i, (uid, n)) in filas.indexed)
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : _fondoTarjeta,
            ),
            children: [
              celda('${i + 1}'),
              celda(
                nombres[uid] ??
                    'Cuenta ${uid.substring(0, uid.length.clamp(0, 6))}',
              ),
              celda('$n', derecha: true),
            ],
          ),
      ],
    );
  }

  static pw.Widget _definiciones() {
    const items = [
      (
        'Vencida',
        'La persona reservó pero no validó su QR en la entrada dentro del plazo; el espacio se liberó.',
      ),
      (
        'Llegaron a tiempo',
        'Reservas terminadas en las que se registró la entrada.',
      ),
      (
        'Llegada estimada',
        'Tiempo calculado al reservar con la ruta por calles de TomTom (con tráfico) o, si no responde, con la distancia en línea recta a 25 km/h.',
      ),
      ('Llegada real', 'Tiempo entre la reserva y el registro de la entrada.'),
      (
        'Periodo',
        'Se incluyen las reservas creadas en el periodo, según la hora del celular que genera el reporte.',
      ),
    ];
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (t, d) in items)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.RichText(
              text: pw.TextSpan(
                children: [
                  pw.TextSpan(
                    text: '$t: ',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      color: _texto,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.TextSpan(
                    text: d,
                    style: pw.TextStyle(fontSize: 8.5, color: _secundario),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ---- Formatos ------------------------------------------------------------

  static String _dos(int n) => n.toString().padLeft(2, '0');

  static String _fechaHora(DateTime f) =>
      '${f.day} ${_meses[f.month - 1]} ${f.year}, ${_dos(f.hour)}:${_dos(f.minute)}';

  static String _textoPeriodo(Reporte r, DateTime ahora) {
    final d = r.desde;
    String fecha(DateTime f) => '${f.day} ${_meses[f.month - 1]} ${f.year}';
    return switch (r.periodo) {
      PeriodoReporte.hoy => 'Hoy · ${fecha(ahora)}',
      _ => '${r.periodo.etiqueta} · ${fecha(d)} – ${fecha(ahora)}',
    };
  }

  static String _pct(double v) => '${(v * 100).round()} %';

  static String _minutos(double? s) => s == null
      ? '-'
      : '${(s / 60).toStringAsFixed(1).replaceAll('.', ',')} min';

  static String _km(double? m) => m == null
      ? '-'
      : m < 1000
      ? '${m.round()} m'
      : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  static String _hora(int h) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12 ${h < 12 ? 'a. m.' : 'p. m.'}';
  }
}
