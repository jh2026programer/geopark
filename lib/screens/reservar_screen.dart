import 'dart:async';
import 'package:flutter/material.dart';
import '../services/configuracion_service.dart';
import '../models/espacio.dart';
import '../models/reserva.dart';
import '../models/suspension.dart';
import '../services/espacio_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../services/suspension_service.dart';

class ReservarScreen extends StatefulWidget {
  final Function(Map<String, String>) onReservaConfirmada;
  final Function(int) onNavegar;
  final bool hayReservaActiva;
  final String userId;

  const ReservarScreen({
    super.key,
    required this.onReservaConfirmada,
    required this.onNavegar,
    required this.hayReservaActiva,
    required this.userId,
  });

  @override
  State<ReservarScreen> createState() => _ReservarScreenState();
}

class _ReservarScreenState extends State<ReservarScreen> {
  // Colores por estado (los mismos de la grilla anterior).
  static const _azul = Color(0xFF2171E5);
  static const _amarillo = Color(0xFFF59E0B);
  static const _verde = Color(0xFF22C55E);
  static const _gris = Color(0xFF2A2A3D);

  final _espacioService = EspacioService();
  final _reservaService = ReservaService();

  /// Todos los espacios, en vivo (un solo listener sobre `espacios/`).
  List<Espacio> _espacios = [];
  bool _cargandoEspacios = true;
  StreamSubscription<List<Espacio>>? _suscripcion;
  Timer? _timerVencidas;
  final _configuracion = ConfiguracionService();
  final _suspensionService = SuspensionService();

  /// Suspensión de esta cuenta (si hay), en vivo: si está vigente no se
  /// puede reservar (lo impiden también las reglas del servidor).
  Suspension? _suspension;
  StreamSubscription<Suspension?>? _suscripcionSuspension;

  bool get _estaSuspendido =>
      _suspension?.vigenteEn(RelojServidor.ahora()) ?? false;

  String? _seleccionadoId;
  bool isLoading = false;

  // Filtros de la lista.
  int? _sotanoFiltro; // null = todos
  bool _soloDisponibles = true;
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _suscripcionSuspension = _suspensionService
        .escucharSuspensionDe(widget.userId)
        .listen((s) {
          if (mounted) setState(() => _suspension = s);
        }, onError: (e) => print("Error leyendo la suspensión: $e"));
    _suscripcion = _espacioService.escucharEspacios().listen(
      (espacios) {
        if (!mounted) return;
        setState(() {
          _espacios = espacios;
          _cargandoEspacios = false;
          // Si el espacio elegido dejó de estar disponible (otro usuario lo
          // reservó), se quita la selección.
          final seleccionado = _seleccionado;
          if (seleccionado != null &&
              seleccionado.estado != EstadoEspacio.disponible) {
            _seleccionadoId = null;
          }
        });
      },
      onError: (e) {
        print("Error escuchando espacios: $e");
        if (mounted) setState(() => _cargandoEspacios = false);
      },
    );
    // Expiración perezosa: al abrir y cada minuto mientras se ve la pantalla,
    // libera los espacios con reservas vencidas (el listener refleja el
    // cambio).
    _expirarVencidas();
    _timerVencidas = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _expirarVencidas(),
    );
  }

  Future<void> _expirarVencidas() async {
    try {
      final espacios = await _espacioService.obtenerEspacios();
      await _reservaService.expirarVencidas(espacios);
    } catch (e) {
      print("Error revisando reservas vencidas: $e");
    }
  }

  @override
  void dispose() {
    _timerVencidas?.cancel();
    _suscripcionSuspension?.cancel();
    _suscripcion?.cancel();
    super.dispose();
  }

  Espacio? get _seleccionado {
    final id = _seleccionadoId;
    if (id == null) return null;
    for (final espacio in _espacios) {
      if (espacio.id == id) return espacio;
    }
    return null;
  }

  List<int> get _sotanos {
    final sotanos = _espacios.map((e) => e.sotano).toSet().toList()..sort();
    return sotanos;
  }

  int _disponiblesEn(int? sotano) => _espacios
      .where(
        (e) =>
            e.estado == EstadoEspacio.disponible &&
            (sotano == null || e.sotano == sotano),
      )
      .length;

  List<Espacio> get _espaciosFiltrados {
    final busqueda = _busqueda.trim().toUpperCase();
    return _espacios.where((e) {
      if (_sotanoFiltro != null && e.sotano != _sotanoFiltro) return false;
      if (_soloDisponibles &&
          e.estado != EstadoEspacio.disponible &&
          e.id != _seleccionadoId) {
        return false;
      }
      if (busqueda.isNotEmpty &&
          !e.numero.toString().contains(busqueda) &&
          !e.codigo.contains(busqueda)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _seleccionarEspacio(Espacio espacio) {
    if (espacio.estado != EstadoEspacio.disponible) return;
    setState(() {
      _seleccionadoId = _seleccionadoId == espacio.id ? null : espacio.id;
    });
  }

  Future<void> _guardarReserva() async {
    final espacio = _seleccionado;
    if (espacio == null) return;

    setState(() => isLoading = true);

    try {
      // Hora del servidor: el vencimiento no depende del reloj del celular.
      final ahora = RelojServidor.ahora();
      final numeroReserva = 'RES-${ahora.millisecondsSinceEpoch}';
      await _suspensionService.verificarQuePuedeReservar(widget.userId);
      // Duración vigente, la que el super_admin configuró en la app.
      final duracion = await _configuracion.leerDuracionReserva();
      final fechaExpiracion = ahora.toUtc().add(duracion);

      final reserva = Reserva(
        numeroReserva: numeroReserva,
        usuarioId: widget.userId,
        espacioId: espacio.id,
        sotano: espacio.sotano,
        numero: espacio.numero,
        estado: EstadoReserva.activa,
        fecha: '${ahora.day}/${ahora.month}/${ahora.year}',
        horaInicio:
            '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}',
        fechaReserva: ahora,
        fechaExpiracion: fechaExpiracion,
      );

      await _reservaService.crearReserva(reserva);

      if (!mounted) return;

      widget.onReservaConfirmada({
        'espacio': espacio.id,
        'codigo': espacio.codigo,
        'sotano': '${espacio.sotano}',
        'fecha': reserva.fecha,
        'horaInicio': reserva.horaInicio,
        'numeroReserva': numeroReserva,
        'estado': 'activa',
        'fechaExpiracion': fechaExpiracion.toIso8601String(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Reserva confirmada'),
          backgroundColor: Colors.green,
        ),
      );

      widget.onNavegar(3);
    } on CuentaSuspendidaException catch (e) {
      if (!mounted) return;
      _mostrarDialogo('Cuenta suspendida', e.toString());
    } on ReservaVigenteException {
      if (!mounted) return;
      setState(() => _seleccionadoId = null);
      _mostrarDialogo(
        'Ya tienes una reserva',
        'Tu cuenta ya tiene una reserva activa (quizás hecha desde otro '
            'dispositivo). Cancélala o termínala antes de reservar otra.',
      );
    } on EspacioNoDisponibleException {
      if (!mounted) return;
      setState(() => _seleccionadoId = null);
      _mostrarDialogo(
        'Espacio no disponible',
        'Otro usuario acaba de reservar ese espacio. Elige otro.',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _confirmar() {
    final suspension = _suspension;
    if (_estaSuspendido && suspension != null) {
      _mostrarDialogo(
        'Cuenta suspendida',
        CuentaSuspendidaException(suspension).toString(),
      );
      return;
    }
    if (widget.hayReservaActiva) {
      _mostrarDialogo('Reserva activa', 'Ya tienes una reserva activa');
      return;
    }
    final espacio = _seleccionado;
    if (espacio == null) {
      _mostrarDialogo('Selecciona un espacio', 'Elige un espacio disponible');
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        title: const Text(
          'Confirmar reserva',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '¿Reservar el espacio ${espacio.codigo} (Sótano ${espacio.sotano})?',
          style: const TextStyle(color: Color(0xFF9AB8D4)),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Color(0xFF3D6E9E)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _guardarReserva();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _azul,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Confirmar',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogo(String titulo, String mensaje) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        title: Text(
          titulo,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          mensaje,
          style: const TextStyle(color: Color(0xFF9AB8D4)),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar', style: TextStyle(color: _azul)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disponibles = _disponiblesEn(null);
    final seleccionado = _seleccionado;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: _azul))
          : Column(
              children: [
                _buildTopbar(disponibles),
                if (_estaSuspendido) _buildAvisoSuspension(),
                _buildFiltros(),
                // Leyenda
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  decoration: const BoxDecoration(color: Color(0xFF0F0F17)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _legendItem(_azul, 'Disponible'),
                      const SizedBox(width: 14),
                      _legendItem(
                        const Color(0xFF1A1A2A),
                        'Ocupado',
                        hasBorder: true,
                      ),
                      const SizedBox(width: 14),
                      _legendItem(_amarillo, 'Reservado'),
                      const SizedBox(width: 14),
                      _legendItem(_verde, 'Seleccionado'),
                    ],
                  ),
                ),
                Expanded(child: _buildLista()),
                _buildConfirmacion(seleccionado),
              ],
            ),
    );
  }

  Widget _buildTopbar(int disponibles) {
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => widget.onNavegar(0),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reservar espacio',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      '$disponibles disponibles de ${_espacios.length} · Selecciona uno',
                      style: const TextStyle(
                        color: Color(0xFF5B9BD5),
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvisoSuspension() {
    final suspension = _suspension!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: const Color(0xFF3B1219),
      child: Row(
        children: [
          const Icon(Icons.block, color: Color(0xFFF87171), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tu cuenta está suspendida ${suspension.textoHasta}. No puedes '
              'reservar.\nMotivo: ${suspension.motivo}',
              style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltros() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      color: const Color(0xFF0F0F17),
      child: Column(
        children: [
          // Búsqueda por número
          TextField(
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            onChanged: (valor) => setState(() => _busqueda = valor),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Buscar por número (ej. 27)',
              hintStyle: const TextStyle(
                color: Color(0xFF3D6E9E),
                fontSize: 12,
              ),
              prefixIcon: const Icon(
                Icons.search,
                color: Color(0xFF5B9BD5),
                size: 18,
              ),
              filled: true,
              fillColor: const Color(0xFF1A1A2A),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chipSotano(null, 'Todos'),
                for (final sotano in _sotanos)
                  _chipSotano(sotano, 'Sótano $sotano'),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Solo disponibles'),
                  selected: _soloDisponibles,
                  onSelected: (valor) =>
                      setState(() => _soloDisponibles = valor),
                  labelStyle: TextStyle(
                    color: _soloDisponibles ? Colors.white : _azul,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  selectedColor: _azul.withOpacity(0.35),
                  checkmarkColor: Colors.white,
                  backgroundColor: const Color(0xFF1A1A2A),
                  side: BorderSide(color: _azul.withOpacity(0.35)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipSotano(int? sotano, String etiqueta) {
    final seleccionado = _sotanoFiltro == sotano;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text('$etiqueta · ${_disponiblesEn(sotano)}'),
        selected: seleccionado,
        onSelected: (_) => setState(() => _sotanoFiltro = sotano),
        labelStyle: TextStyle(
          color: seleccionado ? Colors.white : const Color(0xFF5B9BD5),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
        selectedColor: _azul,
        backgroundColor: const Color(0xFF1A1A2A),
        side: BorderSide(color: _azul.withOpacity(0.35)),
        showCheckmark: false,
      ),
    );
  }

  Widget _buildLista() {
    if (_cargandoEspacios) {
      return const Center(child: CircularProgressIndicator(color: _azul));
    }
    if (_espacios.isEmpty) {
      return _mensajeVacio(
        Icons.local_parking,
        'Aún no hay espacios configurados.',
      );
    }
    final espacios = _espaciosFiltrados;
    if (espacios.isEmpty) {
      return _mensajeVacio(
        Icons.search_off,
        _soloDisponibles
            ? 'No hay espacios disponibles con estos filtros.'
            : 'No hay espacios que coincidan con la búsqueda.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
      itemCount: espacios.length,
      itemBuilder: (context, index) => _buildFila(espacios[index]),
    );
  }

  Widget _mensajeVacio(IconData icono, String texto) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, color: const Color(0xFF3D6E9E), size: 36),
            const SizedBox(height: 10),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF5B9BD5), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFila(Espacio espacio) {
    final esSeleccionado = espacio.id == _seleccionadoId;

    final Color color;
    final String textoEstado;
    if (esSeleccionado) {
      color = _verde;
      textoEstado = 'Seleccionado';
    } else {
      switch (espacio.estado) {
        case EstadoEspacio.disponible:
          color = _azul;
          textoEstado = 'Disponible';
        case EstadoEspacio.reservado:
          color = _amarillo;
          textoEstado = 'Reservado';
        case EstadoEspacio.ocupado:
          color = _gris;
          textoEstado = 'Ocupado';
      }
    }
    final esTocable = espacio.estado == EstadoEspacio.disponible;
    final colorTexto =
        espacio.estado == EstadoEspacio.ocupado && !esSeleccionado
        ? const Color(0xFF4A5568)
        : Colors.white;

    return GestureDetector(
      onTap: esTocable ? () => _seleccionarEspacio(espacio) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: esSeleccionado
              ? _verde.withOpacity(0.15)
              : espacio.estado == EstadoEspacio.ocupado
              ? const Color(0xFF141420)
              : const Color(0xFF132952),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: esSeleccionado
                ? _verde.withOpacity(0.5)
                : color.withOpacity(0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(Icons.motorcycle, color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Espacio ${espacio.codigo}',
                    style: TextStyle(
                      color: colorTexto,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Sótano ${espacio.sotano} · N.º ${espacio.numero}',
                    style: const TextStyle(
                      color: Color(0xFF4A7FA5),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                border: Border.all(color: color.withOpacity(0.3)),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                textoEstado,
                style: TextStyle(
                  color: color == _gris ? const Color(0xFF6B7280) : color,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmacion(Espacio? seleccionado) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: const BoxDecoration(color: Color(0xFF0F0F17)),
      child: Column(
        children: [
          if (seleccionado != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF132952),
                border: Border.all(color: _azul.withOpacity(0.25)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _verde.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.check, color: _verde, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Espacio ${seleccionado.codigo} seleccionado',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Sótano ${seleccionado.sotano} · Disponible ahora',
                          style: const TextStyle(
                            color: Color(0xFF4A7FA5),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _verde.withOpacity(0.15),
                      border: Border.all(color: _verde.withOpacity(0.3)),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'Libre',
                      style: TextStyle(
                        color: _verde,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _confirmar,
              style: ElevatedButton.styleFrom(
                backgroundColor: _azul,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.calendar_today, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Confirmar reserva',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String label, {bool hasBorder = false}) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: hasBorder
                ? Border.all(color: Colors.white.withOpacity(0.1))
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF3D6E9E),
            fontSize: 9,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}
