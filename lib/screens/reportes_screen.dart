import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/reserva.dart';
import '../models/usuario.dart';
import '../services/reserva_service.dart';
import '../services/usuario_service.dart';
import '../theme/paleta.dart';
import '../utils/reporte.dart';
import '../widgets/graficos.dart';
import 'reporte_pdf_screen.dart';

/// Reportes del parqueadero a partir de las reservas.
///
/// - Admin ([completo] = false): reporte del día o de la semana.
/// - Super_admin ([completo] = true): además 30 días, cuentas con más
///   reservas vencidas y validaciones por admin (con nombres).
class ReportesScreen extends StatefulWidget {
  const ReportesScreen({
    super.key,
    required this.completo,
    this.cargarReservas,
    this.cargarUsuarios,
  });

  final bool completo;

  /// Datos de ejemplo para la vista previa; por defecto, Firebase.
  final Future<List<Reserva>> Function()? cargarReservas;
  final Future<List<Usuario>> Function()? cargarUsuarios;

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  final _reservaService = ReservaService();
  final _usuarioService = UsuarioService();

  PeriodoReporte _periodo = PeriodoReporte.hoy;
  List<Reserva>? _reservas;
  Map<String, String> _nombres = const {};
  String? _error;
  DateTime? _actualizado;

  List<PeriodoReporte> get _periodos => widget.completo
      ? PeriodoReporte.values
      : const [PeriodoReporte.hoy, PeriodoReporte.semana];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final reservas =
          await (widget.cargarReservas ?? _reservaService.obtenerReservas)();
      var nombres = _nombres;
      if (widget.completo) {
        // Solo el super_admin puede listar las cuentas.
        final usuarios =
            await (widget.cargarUsuarios ??
                () => _usuarioService.escucharUsuarios().first)();
        nombres = {
          for (final Usuario u in usuarios)
            u.id: u.nombreCorto.isNotEmpty ? u.nombreCorto : u.email,
        };
      }
      if (!mounted) return;
      setState(() {
        _reservas = reservas;
        _nombres = nombres;
        _actualizado = DateTime.now();
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _abrirPdf(Reporte reporte) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportePdfScreen(
          reporte: reporte,
          completo: widget.completo,
          nombres: _nombres,
        ),
      ),
    );
  }

  String _nombre(String uid) =>
      _nombres[uid] ?? 'Cuenta ${uid.substring(0, uid.length.clamp(0, 6))}';

  static String _minutos(double? segundos) => segundos == null
      ? '—'
      : '~${(segundos / 60).toStringAsFixed(1).replaceAll('.', ',')} min';

  static String _porcentaje(double v) => '${(v * 100).round()} %';

  static String _km(double? metros) => metros == null
      ? '—'
      : metros < 1000
      ? '${metros.round()} m'
      : '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  static String _hora(int h) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12 ${h < 12 ? 'a. m.' : 'p. m.'}';
  }

  String _resumenTexto(Reporte r) {
    final pico = r.horaPico;
    return [
      'GeoPark · Reporte (${_periodo.etiqueta.toLowerCase()})',
      'Reservas: ${r.total} · Completadas: ${r.completadas} · '
          'Vencidas: ${r.vencidas} (${_porcentaje(r.tasaVencidas)}) · '
          'Canceladas: ${r.canceladas}',
      'Activas o en curso: ${r.activas + r.enCurso}',
      if (pico != null) 'Hora pico de entradas: ${_hora(pico)}',
      'Llegada estimada promedio: ${_minutos(r.llegadaEstimadaPromedio)} · '
          'real: ${_minutos(r.llegadaRealPromedio)}',
      'Distancia promedio: ${_km(r.distanciaPromedio)}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final reservas = _reservas;
    final reporte = reservas == null
        ? null
        : Reporte.calcular(reservas, _periodo, DateTime.now());

    return Scaffold(
      backgroundColor: p.fondo,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          widget.completo ? 'Reportes' : 'Reporte',
          style: TextStyle(
            color: p.textoCabecera,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          if (reporte != null)
            IconButton(
              tooltip: 'Descargar PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => _abrirPdf(reporte),
            ),
          if (reporte != null)
            IconButton(
              tooltip: 'Copiar resumen',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _resumenTexto(reporte)));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Resumen copiado')),
                );
              },
            ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargar,
          ),
        ],
      ),
      body: _error != null
          ? _mensaje(
              Icons.error_outline,
              'No se pudieron cargar los datos',
              _error!,
            )
          : reporte == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargar,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                children: [
                  _selectorPeriodo(p),
                  if (_actualizado != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Text(
                        'Actualizado a las ${_actualizado!.hour.toString().padLeft(2, '0')}:${_actualizado!.minute.toString().padLeft(2, '0')}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textoTenue, fontSize: 10.5),
                      ),
                    ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _abrirPdf(reporte),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: Text(
                        'Descargar reporte en PDF (${_periodo.etiqueta.toLowerCase()})',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.primarioClaro,
                        side: BorderSide(
                          color: p.primarioClaro.withOpacity(0.5),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._contenido(p, reporte),
                ],
              ),
            ),
    );
  }

  Widget _selectorPeriodo(Paleta p) => Row(
    children: [
      for (final periodo in _periodos) ...[
        if (periodo != _periodos.first) const SizedBox(width: 8),
        Expanded(
          child: ChoiceChip(
            label: SizedBox(
              width: double.infinity,
              child: Text(periodo.etiqueta, textAlign: TextAlign.center),
            ),
            selected: _periodo == periodo,
            showCheckmark: false,
            onSelected: (_) => setState(() => _periodo = periodo),
            selectedColor: p.primario,
            backgroundColor: p.superficie,
            side: BorderSide(color: p.borde),
            labelStyle: TextStyle(
              color: _periodo == periodo ? p.sobrePrimario : p.textoSecundario,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
      ],
    ],
  );

  List<Widget> _contenido(Paleta p, Reporte r) {
    if (r.total == 0) {
      return [
        const SizedBox(height: 40),
        _mensaje(
          Icons.insights_outlined,
          'Sin reservas en este periodo',
          'Cuando haya reservas, aquí verás la ocupación, las horas pico y '
              'los tiempos de llegada.',
        ),
      ];
    }
    final pico = r.horaPico;
    final horas = r.entradasPorHora.sublist(6, 22); // 6 a. m. – 9 p. m.
    final porDia = r.porDia;
    final sotanos = r.porSotano;
    final maxSotano = sotanos.values.fold<int>(0, (a, b) => b > a ? b : a);
    final rangos = r.vencidasPorLlegada;

    return [
      // Resumen
      Row(
        children: [
          _indicador(
            p,
            '${r.total}',
            'Reservas',
            Icons.local_parking,
            p.primario,
          ),
          const SizedBox(width: 8),
          _indicador(
            p,
            '${r.completadas}',
            'Completadas',
            Icons.check_circle_outline,
            p.exito,
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          _indicador(
            p,
            '${r.vencidas}',
            'Vencidas · ${_porcentaje(r.tasaVencidas)}',
            Icons.timer_off_outlined,
            p.errorTexto,
          ),
          const SizedBox(width: 8),
          _indicador(
            p,
            '${r.canceladas}',
            'Canceladas',
            Icons.cancel_outlined,
            p.aviso,
          ),
        ],
      ),
      if (r.activas + r.enCurso > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Ahora: ${r.activas} activa(s) esperando llegar y ${r.enCurso} '
            'moto(s) adentro.',
            style: TextStyle(color: p.textoSecundario, fontSize: 11.5),
          ),
        ),
      const SizedBox(height: 14),

      if (_periodo != PeriodoReporte.hoy)
        _tarjeta(
          p,
          'Reservas por día',
          Icons.bar_chart,
          GraficoBarras(
            valores: [for (final (_, n) in porDia) n],
            etiquetas: [
              for (final (d, _) in porDia)
                _periodo == PeriodoReporte.semana
                    ? const ['L', 'M', 'X', 'J', 'V', 'S', 'D'][d.weekday - 1]
                    : (d.day % 5 == 0 ? '${d.day}' : ''),
            ],
          ),
        ),

      _tarjeta(
        p,
        'Entradas por hora',
        Icons.schedule,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GraficoBarras(
              valores: horas,
              etiquetas: [for (var h = 6; h < 22; h++) h % 3 == 0 ? '$h' : ''],
              resaltar: pico == null ? null : pico - 6,
            ),
            Text(
              pico == null
                  ? 'Aún no hay entradas registradas en este periodo.'
                  : 'Hora pico: ${_hora(pico)} (${r.entradasPorHora[pico]} entradas).',
              style: TextStyle(color: p.textoSecundario, fontSize: 11.5),
            ),
          ],
        ),
      ),

      _tarjeta(
        p,
        'Uso por sótano',
        Icons.layers_outlined,
        Column(
          children: [
            for (final e in sotanos.entries)
              BarraHorizontal(
                etiqueta: 'Sótano ${e.key}',
                valor: '${e.value}',
                proporcion: maxSotano == 0 ? 0 : e.value / maxSotano,
              ),
          ],
        ),
      ),

      _tarjeta(
        p,
        'Llegada y tráfico',
        Icons.route_outlined,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _dato(
              p,
              'Llegada estimada al reservar (promedio)',
              _minutos(r.llegadaEstimadaPromedio),
            ),
            _dato(
              p,
              'Llegada real hasta la entrada (promedio)',
              _minutos(r.llegadaRealPromedio),
            ),
            _dato(
              p,
              'Distancia por calles (promedio)',
              _km(r.distanciaPromedio),
            ),
            if (r.proporcionConTrafico != null)
              _dato(
                p,
                'Estimaciones con tráfico (TomTom)',
                _porcentaje(r.proporcionConTrafico!),
              ),
            const SizedBox(height: 10),
            Text(
              'Reservas vencidas según qué tan lejos estaban',
              style: TextStyle(
                color: p.texto,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            for (final rango in rangos)
              if (rango.total > 0)
                BarraHorizontal(
                  etiqueta: '${rango.etiqueta} · ${rango.total} reservas',
                  valor:
                      '${rango.vencidas} vencidas (${_porcentaje(rango.tasaVencidas)})',
                  proporcion: rango.tasaVencidas,
                  color: p.errorTexto,
                ),
            if (rangos.every((x) => x.total == 0))
              Text(
                'Sin datos suficientes todavía.',
                style: TextStyle(color: p.textoTenue, fontSize: 11.5),
              ),
          ],
        ),
      ),

      if (widget.completo) ...[
        _tarjeta(
          p,
          'Cuentas con más reservas vencidas',
          Icons.person_off_outlined,
          _ranking(
            p,
            r.masVencidas(),
            'vencida(s)',
            p.errorTexto,
            'Nadie dejó vencer reservas en este periodo.',
          ),
        ),
        _tarjeta(
          p,
          'Validaciones por admin',
          Icons.qr_code_scanner,
          _ranking(
            p,
            r.validacionesPorAdmin(),
            'entrada(s)/salida(s)',
            p.primario,
            'Sin entradas ni salidas registradas con admin en este periodo.',
          ),
        ),
      ],
    ];
  }

  Widget _ranking(
    Paleta p,
    List<(String, int)> filas,
    String unidad,
    Color color,
    String vacio,
  ) {
    if (filas.isEmpty) {
      return Text(vacio, style: TextStyle(color: p.textoTenue, fontSize: 11.5));
    }
    final maximo = filas.first.$2;
    return Column(
      children: [
        for (final (uid, n) in filas)
          BarraHorizontal(
            etiqueta: _nombre(uid),
            valor: '$n $unidad',
            proporcion: n / maximo,
            color: color,
          ),
      ],
    );
  }

  Widget _indicador(
    Paleta p,
    String valor,
    String texto,
    IconData icono,
    Color color,
  ) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.borde),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  valor,
                  style: TextStyle(
                    color: p.texto,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  texto,
                  style: TextStyle(color: p.textoTenue, fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tarjeta(Paleta p, String titulo, IconData icono, Widget contenido) =>
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.superficie,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, color: p.primarioClaro, size: 18),
                const SizedBox(width: 8),
                Text(
                  titulo,
                  style: TextStyle(
                    color: p.texto,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            contenido,
          ],
        ),
      );

  Widget _dato(Paleta p, String etiqueta, String valor) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            etiqueta,
            style: TextStyle(color: p.textoSecundario, fontSize: 12),
          ),
        ),
        Text(
          valor,
          style: TextStyle(
            color: p.texto,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _mensaje(IconData icono, String titulo, String texto) {
    final p = context.paleta;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, color: p.textoTenue, size: 40),
            const SizedBox(height: 10),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.texto,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textoSecundario, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
