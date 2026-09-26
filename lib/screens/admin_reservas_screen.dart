import 'dart:async';
import 'package:flutter/material.dart';
import '../models/reserva.dart';
import '../models/usuario.dart';
import '../services/reserva_service.dart';
import '../services/usuario_service.dart';

class AdminReservasScreen extends StatefulWidget {
  const AdminReservasScreen({super.key});

  @override
  State<AdminReservasScreen> createState() => _AdminReservasScreenState();
}

class _AdminReservasScreenState extends State<AdminReservasScreen> {
  List<Map<String, dynamic>> _reservas = [];
  bool _isLoading = true;
  final Map<String, Usuario> _usuariosCache = {};
  final _reservaService = ReservaService();
  final _usuarioService = UsuarioService();

  /// La lista se actualiza sola cuando cambia cualquier reserva (p. ej. una
  /// que expira o se cancela desde otro dispositivo).
  StreamSubscription<List<Reserva>>? _suscripcion;

  @override
  void initState() {
    super.initState();
    _cargarReservas();
    _suscripcion = _reservaService
        .escucharReservas()
        .skip(1)
        .listen(
          (_) => _cargarReservas(mostrarCarga: false),
          onError: (e) => print("Error escuchando reservas: $e"),
        );
  }

  @override
  void dispose() {
    _suscripcion?.cancel();
    super.dispose();
  }

  Future<void> _cargarReservas({bool mostrarCarga = true}) async {
    if (!mounted) return;
    if (mostrarCarga) setState(() => _isLoading = true);

    try {
      final reservas = await _reservaService.obtenerReservas();

      final List<Map<String, dynamic>> reservasList = [];

      for (final reserva in reservas) {
        // Solo mostrar reservas activas o en curso
        if (reserva.estaVigente) {
          final usuarioId = reserva.usuarioId;

          // Obtener datos del usuario (con caché)
          Usuario? usuario = _usuariosCache[usuarioId];
          if (usuario == null) {
            usuario = await _usuarioService.obtenerUsuario(usuarioId);
            if (usuario != null) _usuariosCache[usuarioId] = usuario;
          }

          // Calcular duración
          String duracion = 'Sin calcular';
          final entrada = reserva.horaEntrada;
          final salida = reserva.horaSalida;
          if (entrada != null && salida != null) {
            final diff = salida.difference(entrada);
            final horas = diff.inHours;
            final minutos = diff.inMinutes % 60;
            duracion = '${horas}h ${minutos}min';
          } else if (reserva.estado == EstadoReserva.activa) {
            duracion = 'Pendiente';
          } else if (reserva.estado == EstadoReserva.enCurso) {
            duracion = 'En curso';
          }

          reservasList.add({
            'id': reserva.id,
            'espacio': reserva.espacioId,
            'codigo': reserva.codigoEspacio,
            'sotano': reserva.sotano,
            'numero': reserva.numero,
            'usuarioId': reserva.usuarioId,
            'estudiante': _textoONulo(usuario?.nombre) ?? 'Usuario',
            'correo': usuario?.email ?? '',
            'placa': _textoONulo(usuario?.placa) ?? 'No registrada',
            'horaInicio': reserva.horaInicio,
            'horaFin':
                salida?.toIso8601String().split('T')[1].substring(0, 5) ??
                'Pendiente',
            'duracion': duracion,
            'estado': reserva.estado == EstadoReserva.activa
                ? 'Activa'
                : 'En curso',
          });
        }
      }

      // Ordenar por sótano y número
      reservasList.sort((a, b) {
        final porSotano = (a['sotano'] as int).compareTo(b['sotano'] as int);
        return porSotano != 0
            ? porSotano
            : (a['numero'] as int).compareTo(b['numero'] as int);
      });

      if (!mounted) return;
      setState(() {
        _reservas = reservasList;
        _isLoading = false;
      });
    } catch (e) {
      print("Error cargando reservas: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// El modelo usa `''` para campos ausentes; aquí se tratan como `null` para
  /// que apliquen los textos por defecto.
  String? _textoONulo(String? texto) =>
      (texto == null || texto.isEmpty) ? null : texto;

  Future<void> _cancelarReserva(
    String reservaId,
    String espacio,
    String usuarioId,
  ) async {
    try {
      // Marca la reserva como cancelada_admin y libera el espacio
      await _reservaService.cancelarReserva(
        reservaId: reservaId,
        espacioId: espacio,
        usuarioId: usuarioId,
        porAdmin: true,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Reserva cancelada correctamente'),
            backgroundColor: Colors.green,
          ),
        );
        _cargarReservas(); // Recargar lista
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cancelar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _mostrarDialogoCancelar(
    String reservaId,
    String espacio,
    String usuarioId,
    String estudiante,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        title: const Text(
          'Cancelar reserva',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '¿Estás seguro de cancelar la reserva de $estudiante?',
          style: const TextStyle(color: Color(0xFF9AB8D4)),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('No', style: TextStyle(color: Color(0xFF3D6E9E))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _cancelarReserva(reservaId, espacio, usuarioId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Sí, cancelar',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _verQR(String reservaId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        title: const Text(
          'Código QR',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.qr_code, size: 120, color: Colors.black),
            ),
            const SizedBox(height: 12),
            Text(
              'Reserva ID: $reservaId',
              style: const TextStyle(color: Color(0xFF4A7FA5), fontSize: 11),
            ),
          ],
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

  @override
  Widget build(BuildContext context) {
    final totalActivas = _reservas.length;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: RefreshIndicator(
        onRefresh: _cargarReservas,
        color: const Color(0xFF2171E5),
        backgroundColor: const Color(0xFF1A1A2A),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Topbar
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
                child: Stack(
                  children: [
                    // Glow effects
                    Positioned(
                      top: -50,
                      right: -50,
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2171E5).withOpacity(0.18),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -30,
                      left: -30,
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A3A8C).withOpacity(0.25),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Reservas activas',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Gestión en tiempo real',
                              style: TextStyle(
                                color: Color(0xFF3D6E9E),
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _buildPill(
                                  icon: Icons.circle,
                                  label: '$totalActivas en curso',
                                  color: const Color(0xFF22C55E),
                                ),
                                const SizedBox(width: 8),
                                _buildPill(
                                  icon: Icons.access_time,
                                  label: 'Actualizado ahora',
                                  color: const Color(0xFF5B9BD5),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Lista de reservas
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF2171E5)),
                ),
              )
            else if (_reservas.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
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
                          Icons.event_busy,
                          color: Color(0xFF2A2A3D),
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'No hay reservas activas',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Las reservas aparecerán aquí cuando los estudiantes reserven',
                        style: TextStyle(
                          color: Color(0xFF3D6E9E),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final r = _reservas[index];
                    final isActiva = r['estado'] == 'Activa';

                    return _buildReservaCard(
                      espacio: r['codigo'],
                      sotano: 'Sótano ${r['sotano']}',
                      estudiante: r['estudiante'],
                      correo: r['correo'],
                      placa: r['placa'],
                      horaInicio: r['horaInicio'],
                      estado: r['estado'],
                      isActiva: isActiva,
                      onVerQR: () => _verQR(r['id']),
                      onCancelar: () => _mostrarDialogoCancelar(
                        r['id'],
                        r['espacio'],
                        r['usuarioId'],
                        r['estudiante'],
                      ),
                    );
                  }, childCount: _reservas.length),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        border: Border.all(color: color.withOpacity(0.25)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 11),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReservaCard({
    required String espacio,
    required String sotano,
    required String estudiante,
    required String correo,
    required String placa,
    required String horaInicio,
    required String estado,
    required bool isActiva,
    required VoidCallback onVerQR,
    required VoidCallback onCancelar,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF132952),
        border: Border.all(color: const Color(0xFF2171E5).withOpacity(0.2)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Espacio $espacio · $sotano',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isActiva
                        ? const Color(0xFF22C55E).withOpacity(0.12)
                        : const Color(0xFFF59E0B).withOpacity(0.12),
                    border: Border.all(
                      color: isActiva
                          ? const Color(0xFF22C55E).withOpacity(0.25)
                          : const Color(0xFFF59E0B).withOpacity(0.25),
                    ),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isActiva
                              ? const Color(0xFF22C55E)
                              : const Color(0xFFF59E0B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        estado.toUpperCase(),
                        style: TextStyle(
                          color: isActiva
                              ? const Color(0xFF22C55E)
                              : const Color(0xFFF59E0B),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Info rows
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _infoRow(Icons.person_outline, 'Usuario', estudiante),
                const SizedBox(height: 6),
                _infoRow(Icons.email_outlined, 'Correo', correo),
                const SizedBox(height: 6),
                _infoRow(Icons.two_wheeler, 'Placa', placa),
                const SizedBox(height: 6),
                _infoRow(
                  Icons.access_time,
                  'Desde',
                  '$horaInicio · ${isActiva ? "Pendiente" : "En curso"}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onVerQR,
                    icon: const Icon(Icons.qr_code, size: 14),
                    label: const Text(
                      'Ver QR',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2171E5),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCancelar,
                    icon: const Icon(Icons.close, size: 14),
                    label: const Text(
                      'Cancelar',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFEF4444)),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      foregroundColor: const Color(0xFFF87171),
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

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF3D6E9E), size: 14),
        const SizedBox(width: 9),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF4A7FA5), fontSize: 11),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFFC8DFF5),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
