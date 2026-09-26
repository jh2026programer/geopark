import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/reserva_service.dart';
import 'qr_screen.dart';

class ReservasScreen extends StatefulWidget {
  const ReservasScreen({super.key});

  @override
  State<ReservasScreen> createState() => _ReservasScreenState();
}

class _ReservasScreenState extends State<ReservasScreen> {
  List<Map> todasLasReservas = [];
  Map? reservaActiva;
  bool isLoading = true;
  final _authService = AuthService();
  final _reservaService = ReservaService();

  @override
  void initState() {
    super.initState();
    _cargarReservas();
  }

  Future<void> _cargarReservas() async {
    setState(() => isLoading = true);

    final userId = _authService.usuarioActual?.uid;
    if (userId == null) {
      setState(() => isLoading = false);
      return;
    }

    try {
      final reservas = await _reservaService.obtenerReservasDeUsuario(userId);

      todasLasReservas.clear();
      reservaActiva = null;

      for (final reserva in reservas) {
        final reservaConId = {
          'id': reserva.id,
          'codigo': reserva.codigoEspacio,
          ...reserva.toMap(),
        };
        todasLasReservas.add(reservaConId);

        if (reserva.estaVigente) {
          reservaActiva = reservaConId;
        }
      }

      todasLasReservas.sort((a, b) {
        final fechaA = a['fechaReserva'] ?? '';
        final fechaB = b['fechaReserva'] ?? '';
        return fechaB.compareTo(fechaA);
      });
    } catch (e) {
      print("Error: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  /// Cancelación pedida por el usuario desde la pantalla QR abierta aquí.
  /// Devuelve `true` si se canceló.
  Future<bool> _cancelarReserva({
    required String reservaId,
    required String espacioId,
  }) async {
    var cancelada = false;
    try {
      await _reservaService.cancelarReserva(
        reservaId: reservaId,
        espacioId: espacioId,
        usuarioId: _authService.usuarioActual?.uid ?? '',
      );
      cancelada = true;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Reserva cancelada'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print("Error al cancelar: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
    _cargarReservas();
    return cancelada;
  }

  /// Abre el QR de [reserva] en una ruta propia. Cuando la reserva se cancela
  /// o termina, la ruta se cierra para no dejar a la vista un QR que ya no
  /// sirve; la notificación la agrega `home_screen`, que sigue escuchando.
  void _abrirQR(Map reserva) {
    late final MaterialPageRoute<void> rutaQR;

    // Puede llamarse más de una vez (listener + temporizador de `QRScreen`),
    // o después de que el usuario ya volvió atrás: solo cierra si sigue abierta.
    void cerrarQR() {
      if (!mounted || !rutaQR.isActive) return;
      final navigator = Navigator.of(context);
      if (rutaQR.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(rutaQR);
      }
    }

    rutaQR = MaterialPageRoute<void>(
      builder: (_) => QRScreen(
        reservas: [
          {
            'espacio': reserva['espacio'].toString(),
            'codigo': reserva['codigo'].toString(),
            'sotano': '${reserva['sotano'] ?? 1}',
            'fecha': reserva['fecha'],
            'horaInicio': reserva['horaInicio'],
            'numeroReserva': reserva['id'],
            'estado': reserva['estado'],
            'fechaExpiracion': reserva['fechaExpiracion'],
          },
        ],
        onCancelarReserva: () async {
          final cancelada = await _cancelarReserva(
            reservaId: reserva['id'].toString(),
            espacioId: reserva['espacio'].toString(),
          );
          // Si falló, el QR sigue abierto para reintentar.
          if (cancelada) cerrarQR();
        },
        onReservaFinalizada: (_) {
          cerrarQR();
          _cargarReservas();
        },
      ),
    );

    Navigator.push(context, rutaQR);
  }

  Color _getEstadoColor(String estado) {
    switch (estado) {
      case 'activa':
        return const Color(0xFFFFC107);
      case 'en_curso':
        return const Color(0xFFE05A1F);
      case 'completada':
        return Colors.green;
      case 'cancelada':
      case 'cancelada_admin':
      case 'expirada':
        return const Color(0xFFF87171);
      default:
        return const Color(0xFF3D6E9E);
    }
  }

  String _getEstadoTexto(String estado) {
    switch (estado) {
      case 'activa':
        return 'Activa';
      case 'en_curso':
        return 'En curso';
      case 'completada':
        return 'Completada';
      case 'cancelada':
        return 'Cancelada';
      case 'cancelada_admin':
        return 'Cancelada por admin';
      case 'expirada':
        return 'Expirada';
      default:
        return estado;
    }
  }

  List<Map> get historialReservas {
    if (reservaActiva == null) return todasLasReservas;
    return todasLasReservas
        .where((r) => r['id'] != reservaActiva!['id'])
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final historial = historialReservas;
    final tieneHistorial = historial.isNotEmpty;
    final hayReservaActiva = reservaActiva != null;
    final totalReservas = todasLasReservas.length;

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
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Mis reservas',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hayReservaActiva
                                    ? '1 reserva activa ahora'
                                    : 'Historial de tu actividad',
                                style: const TextStyle(
                                  color: Color(0xFF3D6E9E),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: hayReservaActiva
                                  ? const Color(0xFF22C55E).withOpacity(0.12)
                                  : const Color(0xFF2171E5).withOpacity(0.2),
                              border: Border.all(
                                color: hayReservaActiva
                                    ? const Color(0xFF22C55E).withOpacity(0.3)
                                    : const Color(0xFF2171E5).withOpacity(0.3),
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  hayReservaActiva ? Icons.circle : Icons.list,
                                  color: hayReservaActiva
                                      ? const Color(0xFF22C55E)
                                      : const Color(0xFF5B9BD5),
                                  size: 10,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  hayReservaActiva
                                      ? 'Activa'
                                      : '$totalReservas total',
                                  style: TextStyle(
                                    color: hayReservaActiva
                                        ? const Color(0xFF22C55E)
                                        : const Color(0xFF5B9BD5),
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
                // Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tarjeta de reserva activa
                        if (hayReservaActiva) ...[
                          _buildActiveCard(reservaActiva!),
                          const SizedBox(height: 16),
                        ],
                        // Historial
                        if (tieneHistorial) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Historial',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.1,
                                ),
                              ),
                              Text(
                                '${historial.length} registros',
                                style: const TextStyle(
                                  color: Color(0xFF2171E5),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...historial.map(
                            (reserva) => _buildHistoryItem(reserva),
                          ),
                        ],
                        // Mensaje vacío
                        if (!hayReservaActiva && !tieneHistorial) ...[
                          const SizedBox(height: 60),
                          Center(
                            child: Column(
                              children: [
                                Container(
                                  width: 70,
                                  height: 70,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1A1A2A),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.06),
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: const Icon(
                                    Icons.history,
                                    color: Color(0xFF2A2A3D),
                                    size: 32,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'No tienes reservas',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Reserva un espacio para empezar',
                                  style: TextStyle(
                                    color: Color(0xFF3D6E9E),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildActiveCard(Map reserva) {
    // Insignia: solo el número (cabe en el recuadro); título: código completo.
    final codigo = reserva['codigo'] ?? reserva['espacio'].toString();
    final letraEspacio = '${reserva['numero'] ?? ''}';
    final seccion = 'Sótano ${reserva['sotano'] ?? 1}';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF132952),
        border: Border.all(color: const Color(0xFF2171E5).withOpacity(0.3)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF22C55E),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Reserva activa',
                  style: TextStyle(
                    color: Color(0xFF22C55E),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Main info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Color(0xFF2171E5),
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  child: Center(
                    child: Text(
                      letraEspacio,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Espacio $codigo · $seccion',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'UTS Parqueadero principal',
                        style: TextStyle(
                          color: Color(0xFF4A7FA5),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Meta info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _metaItem(Icons.calendar_today, reserva['fecha'] ?? ''),
                const SizedBox(width: 16),
                _metaItem(
                  Icons.access_time,
                  'Desde las ${reserva['horaInicio'] ?? ''}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Botón QR
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  _abrirQR(reserva);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2171E5),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code, color: Colors.white, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Ver código QR',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaItem(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF3D6E9E), size: 13),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(color: Color(0xFF4A7FA5), fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildHistoryItem(Map reserva) {
    // Insignia: solo el número (cabe en el recuadro); título: código completo.
    final codigo = reserva['codigo'] ?? reserva['espacio'].toString();
    final letraEspacio = '${reserva['numero'] ?? ''}';
    final seccion = 'Sótano ${reserva['sotano'] ?? 1}';
    final estado = reserva['estado'] ?? '';
    // En rojo todo lo que no terminó bien: cancelada (usuario o admin) o
    // expirada.
    final esCancelada =
        estado == 'cancelada' ||
        estado == 'cancelada_admin' ||
        estado == 'expirada';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2A),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF13131F),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: Text(
                letraEspacio,
                style: const TextStyle(
                  color: Color(0xFF2A3A50),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Espacio $codigo · $seccion',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${reserva['fecha']} · ${reserva['horaInicio']}',
                  style: const TextStyle(
                    color: Color(0xFF3D6E9E),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: esCancelada
                  ? const Color(0xFFEF4444).withOpacity(0.12)
                  : const Color(0xFF22C55E).withOpacity(0.12),
              border: Border.all(
                color: esCancelada
                    ? const Color(0xFFEF4444).withOpacity(0.2)
                    : const Color(0xFF22C55E).withOpacity(0.2),
              ),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              _getEstadoTexto(estado),
              style: TextStyle(
                color: esCancelada
                    ? const Color(0xFFF87171)
                    : const Color(0xFF22C55E),
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
