import 'dart:async';
import 'package:flutter/material.dart';
import '../services/configuracion_service.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/reserva.dart';
import '../services/auth_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../utils/codigo_qr.dart';
import 'ruta_screen.dart';

class QRScreen extends StatefulWidget {
  final List<Map<String, String>> reservas;

  /// El usuario pidió cancelar desde esta pantalla. El padre debe escribir la
  /// cancelación en Firebase.
  final VoidCallback onCancelarReserva;

  /// La reserva ya terminó en Firebase (`completada`, `expirada`, o
  /// `cancelada` por alguien más). El padre solo debe actualizar su estado
  /// local; **no** debe escribir en Firebase.
  final void Function(EstadoReserva estadoFinal) onReservaFinalizada;

  const QRScreen({
    super.key,
    required this.reservas,
    required this.onCancelarReserva,
    required this.onReservaFinalizada,
  });

  @override
  State<QRScreen> createState() => _QRScreenState();
}

class _QRScreenState extends State<QRScreen> {
  int _segundosRestantes = 0;
  Timer? _timer;
  bool _esModoSalida = false;
  // Evita notificar como "finalizada" la cancelación que el propio usuario
  // pidió desde esta pantalla (el listener también la recibe).
  bool _cancelacionPropia = false;
  String? _reservaId;
  String? _fechaExpiracion;
  StreamSubscription<Reserva?>? _reservaSubscription;
  final _authService = AuthService();
  final _reservaService = ReservaService();

  @override
  void initState() {
    super.initState();
    if (widget.reservas.isNotEmpty) {
      _reservaId = widget.reservas.last['numeroReserva'];
      _fechaExpiracion = widget.reservas.last['fechaExpiracion'];
      // Si ya se registró la entrada, no hay temporizador de ingreso que
      // correr (si no, al abrir esta pantalla tarde se "expiraría").
      _esModoSalida =
          widget.reservas.last['estado'] == EstadoReserva.enCurso.valor;
      _escucharCambiosReserva();
      _calcularTiempoRestante();
      _iniciarTimer();
    }
  }

  void _escucharCambiosReserva() {
    if (_reservaId == null) return;

    _reservaSubscription = _reservaService.escucharReserva(_reservaId!).listen((
      reserva,
    ) {
      if (reserva != null && mounted) {
        final estado = reserva.estado;

        print("📢 Estado reserva actualizado: ${estado.valor}");

        if (estado == EstadoReserva.enCurso) {
          setState(() {
            _esModoSalida = true;
            _timer?.cancel();
          });
        } else if (!reserva.estaVigente) {
          // Cualquier estado final: completada, expirada, cancelada o
          // cancelada_admin.
          _timer?.cancel();
          final esCancelacionPropia =
              estado == EstadoReserva.cancelada && _cancelacionPropia;
          if (!esCancelacionPropia) {
            widget.onReservaFinalizada(estado);
          }
        }
      }
    });
  }

  void _calcularTiempoRestante() {
    if (_esModoSalida || _fechaExpiracion == null) return;

    try {
      final expiracion = DateTime.parse(_fechaExpiracion!);
      final ahora = RelojServidor.ahora().toUtc();
      final diferencia = expiracion.difference(ahora).inSeconds;

      if (diferencia <= 0) {
        _expiracionCancelar();
      } else {
        _segundosRestantes = diferencia;
      }
    } catch (e) {
      print("Error calculando tiempo: $e");
      _segundosRestantes = ConfiguracionService.duracionReserva.inSeconds;
    }
  }

  void _iniciarTimer() {
    if (_esModoSalida || _segundosRestantes <= 0) return;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_segundosRestantes <= 1) {
        _expiracionCancelar();
        t.cancel();
      } else {
        setState(() {
          _segundosRestantes--;
        });
      }
    });
  }

  Future<void> _expiracionCancelar() async {
    if (_reservaId == null) return;

    print("⏰ Cancelando reserva por expiración: $_reservaId");

    try {
      final expirada = await _reservaService.expirarReserva(_reservaId!);

      // Si no estaba `activa` (p. ej. ya entró), no se toca nada: el listener
      // refleja el estado real.
      if (expirada && mounted) {
        widget.onReservaFinalizada(EstadoReserva.expirada);
      }
    } catch (e) {
      print("Error en expiración: $e");
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _reservaSubscription?.cancel();
    super.dispose();
  }

  String _formatearTiempo(int segundos) {
    final m = (segundos ~/ 60).toString().padLeft(2, '0');
    final s = (segundos % 60).toString().padLeft(2, '0');
    return '${m}m ${s}s';
  }

  String _generarDatosQR(Map<String, String> reserva) {
    return CodigoQrReserva.generar(
      reservaId: reserva['numeroReserva'] ?? '',
      espacioId: reserva['espacio'] ?? '',
      horaInicio: reserva['horaInicio'] ?? '',
      usuarioId: _authService.usuarioActual?.uid ?? '',
    );
  }

  void _cancelarReservaManual() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        title: const Text(
          'Cancelar reserva',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          '¿Estás seguro que deseas cancelar tu reserva?',
          style: TextStyle(color: Color(0xFF9AB8D4)),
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
              _timer?.cancel();
              _cancelacionPropia = true;
              widget.onCancelarReserva();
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

  @override
  Widget build(BuildContext context) {
    if (widget.reservas.isEmpty) {
      return _buildVacio();
    }

    final reserva = widget.reservas.last;

    if (_esModoSalida) {
      return _buildPantallaSalida(reserva);
    }

    final datosQR = _generarDatosQR(reserva);
    final estaVencido = _segundosRestantes <= 0;
    final letraEspacio = 'Sótano ${reserva['sotano'] ?? '1'}';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Contenido superior
                      Column(
                        children: [
                          const SizedBox(height: 8),
                          // Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () => Navigator.pop(context),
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
                                const Spacer(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Título
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 18),
                            child: Text(
                              'Código QR',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 18),
                            child: Text(
                              'Muéstralo al ingresar al parqueadero',
                              style: TextStyle(
                                color: Color(0xFF3D6E9E),
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          // QR Box (tamaño responsivo)
                          Center(
                            child: Container(
                              width: MediaQuery.of(context).size.width * 0.55,
                              height: MediaQuery.of(context).size.width * 0.55,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: estaVencido
                                  ? Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.qr_code,
                                            size: 60,
                                            color: Colors.grey.shade400,
                                          ),
                                          const SizedBox(height: 8),
                                          const Text(
                                            'QR Expirado',
                                            style: TextStyle(
                                              color: Colors.red,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : QrImageView(
                                      data: datosQR,
                                      version: QrVersions.auto,
                                      size:
                                          MediaQuery.of(context).size.width *
                                          0.45,
                                      backgroundColor: Colors.white,
                                      errorCorrectionLevel:
                                          QrErrorCorrectLevel.H,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Timer pill
                          if (!estaVencido)
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF2171E5,
                                  ).withOpacity(0.15),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF2171E5,
                                    ).withOpacity(0.3),
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.access_time,
                                      color: Color(0xFF5B9BD5),
                                      size: 14,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatearTiempo(_segundosRestantes),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Tiempo de validez',
                                      style: TextStyle(
                                        color: Color(0xFF3D6E9E),
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 16),
                          // Info Card
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A1A2A),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.06),
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: [
                                _infoRow(
                                  'Número de reserva',
                                  reserva['numeroReserva'] ?? '',
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color(0xFF2A2A3D),
                                ),
                                _infoRow(
                                  'Espacio asignado',
                                  '${reserva['codigo'] ?? reserva['espacio']} · $letraEspacio',
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color(0xFF2A2A3D),
                                ),
                                _infoRow(
                                  'Estado',
                                  estaVencido ? 'Expirada' : 'Activa',
                                  isGreen: !estaVencido,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      // Ruta al parqueadero (opción D) mientras va en camino.
                      if (!estaVencido && !_esModoSalida)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                // `true`: desde el mapa pidió cancelar
                                // (porque no alcanza a llegar).
                                final cancelar = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => RutaScreen(
                                      fechaExpiracion: DateTime.tryParse(
                                        reserva['fechaExpiracion'] ?? '',
                                      ),
                                      codigoEspacio:
                                          reserva['codigo'] ??
                                          reserva['espacio'],
                                      reservaId: reserva['numeroReserva'],
                                    ),
                                  ),
                                );
                                if (cancelar == true && mounted) {
                                  _cancelarReservaManual();
                                }
                              },
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text(
                                'Ver ruta al parqueadero',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2171E5),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Botón cancelar (siempre al final)
                      if (!estaVencido && !_esModoSalida)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                          child: GestureDetector(
                            onTap: _cancelarReservaManual,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withOpacity(0.1),
                                border: Border.all(
                                  color: const Color(
                                    0xFFEF4444,
                                  ).withOpacity(0.2),
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.close,
                                    color: Color(0xFFF87171),
                                    size: 16,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Cancelar reserva',
                                    style: TextStyle(
                                      color: Color(0xFFF87171),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildVacio() {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A2A),
                  border: Border.all(color: Colors.white.withOpacity(0.06)),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.qr_code,
                  color: Color(0xFF2A2A3D),
                  size: 34,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'No tienes reservas activas',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Reserva un espacio para generar tu QR',
                style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPantallaSalida(Map<String, String> reserva) {
    final datosQR = _generarDatosQR(reserva);
    final letraEspacio = 'Sótano ${reserva['sotano'] ?? '1'}';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: 8),
                          // Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () => Navigator.pop(context),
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
                                const Spacer(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Título
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 18),
                            child: Text(
                              'Código QR',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 18),
                            child: Text(
                              'Muéstralo al salir del parqueadero',
                              style: TextStyle(
                                color: Color(0xFF3D6E9E),
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          // QR Box
                          Center(
                            child: Container(
                              width: MediaQuery.of(context).size.width * 0.55,
                              height: MediaQuery.of(context).size.width * 0.55,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: QrImageView(
                                data: datosQR,
                                version: QrVersions.auto,
                                size: MediaQuery.of(context).size.width * 0.45,
                                backgroundColor: Colors.white,
                                errorCorrectionLevel: QrErrorCorrectLevel.H,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Badge salida
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 7,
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
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Color(0xFF22C55E),
                                    size: 14,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'QR válido para SALIDA',
                                    style: TextStyle(
                                      color: Color(0xFF22C55E),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Info Card
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A1A2A),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.06),
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: [
                                _infoRow(
                                  'Número de reserva',
                                  reserva['numeroReserva'] ?? '',
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color(0xFF2A2A3D),
                                ),
                                _infoRow(
                                  'Espacio asignado',
                                  '${reserva['codigo'] ?? reserva['espacio']} · $letraEspacio',
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color(0xFF2A2A3D),
                                ),
                                _infoRow(
                                  'Estado',
                                  'En curso (esperando salida)',
                                  isGreen: false,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool isGreen = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF3D6E9E),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: isGreen ? const Color(0xFF22C55E) : Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
