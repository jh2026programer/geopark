import 'dart:async';
import 'package:flutter/material.dart';
import '../models/reserva.dart';
import '../services/espacio_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';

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
  int? espacioSeleccionado;
  String? seccionSeleccionada;
  bool isLoading = false;
  Map<int, int> estadoEspacios = {};
  final List<StreamSubscription> _listeners = [];
  final _espacioService = EspacioService();
  final _reservaService = ReservaService();
  Timer? _timerVencidas;

  @override
  void initState() {
    super.initState();
    _escucharEstadosEspacios();
    // Expiración perezosa: al abrir y cada minuto mientras se ve la pantalla,
    // libera los espacios con reservas vencidas (los listeners de arriba
    // reflejan el cambio).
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

  void _escucharEstadosEspacios() {
    for (int i = 1; i <= 24; i++) {
      _listeners.add(
        _espacioService.escucharEstado(i).listen((estado) {
          if (mounted) {
            setState(() {
              estadoEspacios[i] = estado.valor;
            });
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    _timerVencidas?.cancel();
    for (final listener in _listeners) {
      listener.cancel();
    }
    _listeners.clear();
    super.dispose();
  }

  bool _esOcupado(int numero) {
    final estado = estadoEspacios[numero] ?? 0;
    return estado == 1;
  }

  bool _estaReservadoPorOtro(int numero) {
    final estado = estadoEspacios[numero] ?? 0;
    // estado 2 significa reservado (por cualquier usuario)
    // Si está reservado por otro usuario (no es el seleccionado actualmente)
    return estado == 2 && espacioSeleccionado != numero;
  }

  bool _esSeleccionado(int numero) {
    return espacioSeleccionado == numero;
  }

  bool _esDisponible(int numero) {
    final estado = estadoEspacios[numero] ?? 0;
    return estado == 0;
  }

  bool _esTocable(int numero) {
    final estado = estadoEspacios[numero] ?? 0;
    return estado == 0;
  }

  void _seleccionarEspacio(int numero, String seccion) {
    if (!_esTocable(numero)) return;
    setState(() {
      if (espacioSeleccionado == numero) {
        espacioSeleccionado = null;
        seccionSeleccionada = null;
      } else {
        espacioSeleccionado = numero;
        seccionSeleccionada = seccion;
      }
    });
  }

  Future<void> _guardarReserva() async {
    if (espacioSeleccionado == null) return;

    setState(() => isLoading = true);

    try {
      // Hora del servidor: el vencimiento no depende del reloj del celular.
      final ahora = RelojServidor.ahora();
      final numeroReserva = 'RES-${ahora.millisecondsSinceEpoch}';
      final fechaExpiracion = ahora.toUtc().add(const Duration(minutes: 10));

      final reserva = Reserva(
        numeroReserva: numeroReserva,
        usuarioId: widget.userId,
        espacio: espacioSeleccionado!,
        seccion: seccionSeleccionada ?? '',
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
        'espacio': '$espacioSeleccionado',
        'seccion': seccionSeleccionada ?? '',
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
    } on EspacioNoDisponibleException {
      if (!mounted) return;
      setState(() {
        espacioSeleccionado = null;
        seccionSeleccionada = null;
      });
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
    if (widget.hayReservaActiva) {
      _mostrarDialogo('Reserva activa', 'Ya tienes una reserva activa');
      return;
    }
    if (espacioSeleccionado == null) {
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
          '¿Reservar espacio #${_getLetra(espacioSeleccionado!, seccionSeleccionada!)} - $seccionSeleccionada?',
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
              backgroundColor: const Color(0xFF2171E5),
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
            child: const Text(
              'Cerrar',
              style: TextStyle(color: Color(0xFF2171E5)),
            ),
          ),
        ],
      ),
    );
  }

  int _getEspaciosDisponibles() {
    int disponibles = 0;
    for (int i = 1; i <= 24; i++) {
      if (_esDisponible(i)) disponibles++;
    }
    return disponibles;
  }

  String _getLetra(int numero, String seccion) {
    if (seccion == 'Sección A') {
      return 'A$numero';
    } else {
      return 'B${numero - 12}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final disponibles = _getEspaciosDisponibles();
    final haySeleccionado = espacioSeleccionado != null;
    final espacioActual = espacioSeleccionado ?? 0;
    final seccionActual = seccionSeleccionada ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2171E5)),
            )
          : Column(
              children: [
                // Topbar
                Container(
                  decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      child: Row(
                        children: [
                          // Botón volver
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
                          // Título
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
                                  '$disponibles disponibles · Selecciona uno',
                                  style: const TextStyle(
                                    color: Color(0xFF5B9BD5),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Botón filtrar (solo visual por ahora)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2171E5).withOpacity(0.2),
                              border: Border.all(
                                color: const Color(
                                  0xFF2171E5,
                                ).withOpacity(0.35),
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.tune,
                                  color: Color(0xFF5B9BD5),
                                  size: 13,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Filtrar',
                                  style: TextStyle(
                                    color: Color(0xFF5B9BD5),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Leyenda (4 estados)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: const BoxDecoration(color: Color(0xFF0F0F17)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _legendItem(const Color(0xFF2171E5), 'Disponible'),
                      const SizedBox(width: 14),
                      _legendItem(
                        const Color(0xFF1A1A2A),
                        'Ocupado',
                        hasBorder: true,
                      ),
                      const SizedBox(width: 14),
                      _legendItem(const Color(0xFFF59E0B), 'Reservado'),
                      const SizedBox(width: 14),
                      _legendItem(const Color(0xFF22C55E), 'Seleccionado'),
                    ],
                  ),
                ),
                // Grid de espacios
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                    child: Column(
                      children: [
                        // Sección A
                        _buildSectionLabel('Sección A'),
                        const SizedBox(height: 6),
                        _buildGrid(1, 12, 'Sección A'),
                        const SizedBox(height: 8),
                        _buildRoad(),
                        const SizedBox(height: 8),
                        // Sección B
                        _buildSectionLabel('Sección B'),
                        const SizedBox(height: 6),
                        _buildGrid(13, 24, 'Sección B'),
                      ],
                    ),
                  ),
                ),
                // Área de confirmación
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  decoration: const BoxDecoration(color: Color(0xFF0F0F17)),
                  child: Column(
                    children: [
                      if (haySeleccionado) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF132952),
                            border: Border.all(
                              color: const Color(0xFF2171E5).withOpacity(0.25),
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF22C55E,
                                  ).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(
                                  Icons.check,
                                  color: Color(0xFF22C55E),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Espacio ${_getLetra(espacioActual, seccionActual)} seleccionado',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      '$seccionActual · Disponible ahora',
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
                                  color: const Color(
                                    0xFF22C55E,
                                  ).withOpacity(0.15),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF22C55E,
                                    ).withOpacity(0.3),
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Text(
                                  'Libre',
                                  style: TextStyle(
                                    color: Color(0xFF22C55E),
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
                            backgroundColor: const Color(0xFF2171E5),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.calendar_today,
                                color: Colors.white,
                                size: 18,
                              ),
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

  Widget _buildSectionLabel(String text) {
    return Row(
      children: [
        Expanded(
          child: Container(height: 1, color: Colors.white.withOpacity(0.06)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF2A3A50),
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Expanded(
          child: Container(height: 1, color: Colors.white.withOpacity(0.06)),
        ),
      ],
    );
  }

  Widget _buildRoad() {
    return Container(
      height: 10,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2A),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        child: Container(
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(0.12),
                Colors.white.withOpacity(0.12),
                Colors.transparent,
                Colors.white.withOpacity(0.12),
              ],
              stops: const [0.0, 0.3, 0.5, 0.7],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGrid(int start, int end, String seccion) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 7,
        mainAxisSpacing: 7,
        childAspectRatio: 1,
      ),
      itemCount: end - start + 1,
      itemBuilder: (context, index) {
        final numero = start + index;
        return _buildSpace(numero, seccion);
      },
    );
  }

  Widget _buildSpace(int numero, String seccion) {
    final isDisponible = _esDisponible(numero);
    final isOcupado = _esOcupado(numero);
    final isReservado = _estaReservadoPorOtro(numero);
    final isSeleccionado = _esSeleccionado(numero);

    Color bgColor;
    Color borderColor;
    Color textColor;
    Color iconColor;
    Color dotColor;

    if (isSeleccionado) {
      bgColor = const Color(0xFF22C55E).withOpacity(0.15);
      borderColor = const Color(0xFF22C55E).withOpacity(0.4);
      textColor = const Color(0xFF22C55E);
      iconColor = const Color(0xFF22C55E);
      dotColor = const Color(0xFF22C55E);
    } else if (isReservado) {
      // ✅ COLOR AMARILLO para reservado por otro usuario
      bgColor = const Color(0xFFF59E0B).withOpacity(0.12);
      borderColor = const Color(0xFFF59E0B).withOpacity(0.3);
      textColor = const Color(0xFFF59E0B);
      iconColor = const Color(0xFFF59E0B);
      dotColor = const Color(0xFFF59E0B);
    } else if (isOcupado) {
      bgColor = const Color(0xFF141420);
      borderColor = Colors.white.withOpacity(0.05);
      textColor = const Color(0xFF2A2A3D);
      iconColor = const Color(0xFF2A2A3D);
      dotColor = const Color(0xFF2A2A3D);
    } else {
      // Disponible
      bgColor = const Color(0xFF132952);
      borderColor = const Color(0xFF2171E5).withOpacity(0.3);
      textColor = Colors.white;
      iconColor = const Color(0xFF2171E5);
      dotColor = const Color(0xFF2171E5);
    }

    return GestureDetector(
      onTap: () => _seleccionarEspacio(numero, seccion),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.motorcycle, color: iconColor, size: 15),
                  const SizedBox(height: 2),
                  Text(
                    _getLetra(numero, seccion),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
