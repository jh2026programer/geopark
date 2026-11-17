import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/reserva_service.dart';
import 'qr_screen.dart';
import '../theme/paleta.dart';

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
  /// No espera la respuesta del servidor para avisar (con mala señal la
  /// pantalla parecía congelada); si el servidor la rechaza, se avisa y la
  /// lista vuelve a mostrar la reserva.
  Future<void> _cancelarReserva({
    required String reservaId,
    required String espacioId,
  }) async {
    final mensajero = ScaffoldMessenger.of(context);
    final envio = _reservaService.cancelarReserva(
      reservaId: reservaId,
      espacioId: espacioId,
      usuarioId: _authService.usuarioActual?.uid ?? '',
    );
    mensajero.showSnackBar(
      const SnackBar(
        content: Text('✅ Reserva cancelada'),
        backgroundColor: Colors.green,
      ),
    );
    try {
      await envio;
    } catch (e) {
      debugPrint('No se pudo cancelar la reserva: $e');
      mensajero.showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo cancelar la reserva. Revisa tu conexión e inténtalo '
            'de nuevo.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
    if (mounted) _cargarReservas();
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
        onCancelarReserva: () {
          // Se cierra al instante; si el servidor la rechaza, se avisa.
          cerrarQR();
          _cancelarReserva(
            reservaId: reserva['id'].toString(),
            espacioId: reserva['espacio'].toString(),
          );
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
        return context.paleta.aviso;
      case 'en_curso':
        return context.paleta.naranja;
      case 'completada':
        return Colors.green;
      case 'cancelada':
      case 'cancelada_admin':
      case 'expirada':
        return context.paleta.errorTexto;
      default:
        return context.paleta.textoTenue;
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
      backgroundColor: context.paleta.fondo,
      body: isLoading
          ? Center(
              child: CircularProgressIndicator(color: context.paleta.primario),
            )
          : Column(
              children: [
                // Topbar
                Container(
                  decoration: BoxDecoration(color: context.paleta.cabecera),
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
                              Text(
                                'Mis reservas',
                                style: TextStyle(
                                  color: context.paleta.texto,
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
                                style: TextStyle(
                                  color: context.paleta.textoTenue,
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
                                  ? context.paleta.exito.withOpacity(0.12)
                                  : context.paleta.primario.withOpacity(0.2),
                              border: Border.all(
                                color: hayReservaActiva
                                    ? context.paleta.exito.withOpacity(0.3)
                                    : context.paleta.primario.withOpacity(0.3),
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  hayReservaActiva ? Icons.circle : Icons.list,
                                  color: hayReservaActiva
                                      ? context.paleta.exito
                                      : context.paleta.primarioClaro,
                                  size: 10,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  hayReservaActiva
                                      ? 'Activa'
                                      : '$totalReservas total',
                                  style: TextStyle(
                                    color: hayReservaActiva
                                        ? context.paleta.exito
                                        : context.paleta.primarioClaro,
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
                              Text(
                                'Historial',
                                style: TextStyle(
                                  color: context.paleta.texto,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.1,
                                ),
                              ),
                              Text(
                                '${historial.length} registros',
                                style: TextStyle(
                                  color: context.paleta.primario,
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
                                    color: context.paleta.superficie,
                                    border: Border.all(
                                      color: context.paleta.texto.withOpacity(
                                        0.06,
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Icon(
                                    Icons.history,
                                    color: context.paleta.divisor,
                                    size: 32,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No tienes reservas',
                                  style: TextStyle(
                                    color: context.paleta.texto,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Reserva un espacio para empezar',
                                  style: TextStyle(
                                    color: context.paleta.textoTenue,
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
        color: context.paleta.destacada,
        border: Border.all(color: context.paleta.primario.withOpacity(0.3)),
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
                  decoration: BoxDecoration(
                    color: context.paleta.exito,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Reserva activa',
                  style: TextStyle(
                    color: context.paleta.exito,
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
                  decoration: BoxDecoration(
                    color: context.paleta.primario,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                  ),
                  child: Center(
                    child: Text(
                      letraEspacio,
                      style: TextStyle(
                        color: context.paleta.sobrePrimario,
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
                        style: TextStyle(
                          color: context.paleta.texto,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'UTS Parqueadero principal',
                        style: TextStyle(
                          color: context.paleta.textoAtenuado,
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
                  backgroundColor: context.paleta.primario,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.qr_code,
                      color: context.paleta.sobrePrimario,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Ver código QR',
                      style: TextStyle(
                        color: context.paleta.sobrePrimario,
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
        Icon(icon, color: context.paleta.textoTenue, size: 13),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(color: context.paleta.textoAtenuado, fontSize: 11),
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
        color: context.paleta.superficie,
        border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.paleta.superficieAlta,
              border: Border.all(color: context.paleta.texto.withOpacity(0.08)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: Text(
                letraEspacio,
                style: TextStyle(
                  color: context.paleta.deshabilitado,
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
                  style: TextStyle(
                    color: context.paleta.texto,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '${reserva['fecha']} · ${reserva['horaInicio']}',
                  style: TextStyle(
                    color: context.paleta.textoTenue,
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
                  ? context.paleta.error.withOpacity(0.12)
                  : context.paleta.exito.withOpacity(0.12),
              border: Border.all(
                color: esCancelada
                    ? context.paleta.error.withOpacity(0.2)
                    : context.paleta.exito.withOpacity(0.2),
              ),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              _getEstadoTexto(estado),
              style: TextStyle(
                color: esCancelada
                    ? context.paleta.errorTexto
                    : context.paleta.exito,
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
