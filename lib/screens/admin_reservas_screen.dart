import 'dart:async';
import 'package:flutter/material.dart';
import '../models/reserva.dart';
import '../models/usuario.dart';
import '../services/reserva_service.dart';
import '../services/usuario_service.dart';
import '../theme/paleta.dart';
import '../utils/moto.dart';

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
    // Antes cada cambio volvía a descargar todas las reservas (dos veces los
    // mismos datos) y dos cargas seguidas podían terminar en desorden y
    // dejar la lista vieja. Ahora se usa lo que trae el listener.
    _suscripcion = _reservaService.escucharReservas().listen(
      _mostrarReservas,
      onError: (e) {
        debugPrint('Error escuchando reservas: $e');
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  /// Para descartar resultados de una carga anterior que termine tarde.
  int _version = 0;

  @override
  void dispose() {
    _suscripcion?.cancel();
    super.dispose();
  }

  /// Deslizar hacia abajo para recargar.
  Future<void> _cargarReservas() async {
    try {
      await _mostrarReservas(await _reservaService.obtenerReservas());
    } catch (e) {
      debugPrint('Error cargando reservas: $e');
    }
  }

  Future<void> _mostrarReservas(List<Reserva> reservas) async {
    final version = ++_version;
    try {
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
            'moto': DatosMoto.texto(usuario?.marca ?? '', usuario?.color ?? ''),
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

      if (!mounted || version != _version) return;
      setState(() {
        _reservas = reservasList;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error cargando reservas: $e');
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
      }
    } catch (e) {
      debugPrint('No se pudo cancelar la reserva: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo cancelar. Revisa la conexión e inténtalo de nuevo.',
            ),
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
        backgroundColor: context.paleta.superficie,
        title: Text(
          'Cancelar reserva',
          style: TextStyle(
            color: context.paleta.texto,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '¿Estás seguro de cancelar la reserva de $estudiante?',
          style: TextStyle(color: context.paleta.textoSecundario),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'No',
              style: TextStyle(color: context.paleta.textoTenue),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _cancelarReserva(reservaId, espacio, usuarioId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Sí, cancelar',
              style: TextStyle(color: context.paleta.sobrePrimario),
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
        backgroundColor: context.paleta.superficie,
        title: Text(
          'Código QR',
          style: TextStyle(
            color: context.paleta.texto,
            fontWeight: FontWeight.bold,
          ),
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
              child: const Icon(Icons.qr_code, size: 120, color: Colors.black),
            ),
            const SizedBox(height: 12),
            Text(
              'Reserva ID: $reservaId',
              style: TextStyle(
                color: context.paleta.textoAtenuado,
                fontSize: 11,
              ),
            ),
          ],
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cerrar',
              style: TextStyle(color: context.paleta.primario),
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
      backgroundColor: context.paleta.fondo,
      body: RefreshIndicator(
        onRefresh: _cargarReservas,
        color: context.paleta.primario,
        backgroundColor: context.paleta.superficie,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Topbar
            SliverToBoxAdapter(
              child: Container(
                decoration: BoxDecoration(color: context.paleta.cabecera),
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
                          color: context.paleta.primario.withOpacity(0.18),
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
                          color: context.paleta.degradadoB.withOpacity(0.25),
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
                            Text(
                              'Reservas activas',
                              style: TextStyle(
                                color: context.paleta.texto,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Gestión en tiempo real',
                              style: TextStyle(
                                color: context.paleta.textoTenue,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _buildPill(
                                  icon: Icons.circle,
                                  label: '$totalActivas en curso',
                                  color: context.paleta.exito,
                                ),
                                const SizedBox(width: 8),
                                _buildPill(
                                  icon: Icons.access_time,
                                  label: 'Actualizado ahora',
                                  color: context.paleta.primarioClaro,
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
              SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(
                    color: context.paleta.primario,
                  ),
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
                          color: context.paleta.superficie,
                          border: Border.all(
                            color: context.paleta.texto.withOpacity(0.06),
                          ),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Icon(
                          Icons.event_busy,
                          color: context.paleta.divisor,
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'No hay reservas activas',
                        style: TextStyle(
                          color: context.paleta.texto,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Las reservas aparecerán aquí cuando los estudiantes reserven',
                        style: TextStyle(
                          color: context.paleta.textoTenue,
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
                      moto: r['moto'],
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
    required String moto,
    required String horaInicio,
    required String estado,
    required bool isActiva,
    required VoidCallback onVerQR,
    required VoidCallback onCancelar,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.paleta.destacada,
        border: Border.all(color: context.paleta.primario.withOpacity(0.2)),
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
                  style: TextStyle(
                    color: context.paleta.texto,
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
                        ? context.paleta.exito.withOpacity(0.12)
                        : context.paleta.aviso.withOpacity(0.12),
                    border: Border.all(
                      color: isActiva
                          ? context.paleta.exito.withOpacity(0.25)
                          : context.paleta.aviso.withOpacity(0.25),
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
                              ? context.paleta.exito
                              : context.paleta.aviso,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        estado.toUpperCase(),
                        style: TextStyle(
                          color: isActiva
                              ? context.paleta.exito
                              : context.paleta.aviso,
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
                if (moto.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _infoRow(Icons.sell_outlined, 'Moto', moto),
                ],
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
                      backgroundColor: context.paleta.primario,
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
                      side: BorderSide(color: context.paleta.error),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      foregroundColor: context.paleta.errorTexto,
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
        Icon(icon, color: context.paleta.textoTenue, size: 14),
        const SizedBox(width: 9),
        Text(
          label,
          style: TextStyle(color: context.paleta.textoAtenuado, fontSize: 11),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: context.paleta.textoClaro,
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
