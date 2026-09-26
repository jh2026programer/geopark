import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models/reserva.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../utils/codigo_qr.dart';

class AdminQRScreen extends StatefulWidget {
  const AdminQRScreen({super.key});

  @override
  State<AdminQRScreen> createState() => _AdminQRScreenState();
}

class _AdminQRScreenState extends State<AdminQRScreen>
    with SingleTickerProviderStateMixin {
  MobileScannerController cameraController = MobileScannerController();
  bool _escaneado = false;
  bool _torchOn = false;
  late AnimationController _scanAnimationController;
  late Animation<double> _scanAnimation;
  final _reservaService = ReservaService();

  @override
  void initState() {
    super.initState();
    _scanAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _scanAnimation = Tween<double>(begin: 0.1, end: 0.9).animate(
      CurvedAnimation(
        parent: _scanAnimationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _scanAnimationController.dispose();
    cameraController.dispose();
    super.dispose();
  }

  Future<void> _procesarQR(String valor) async {
    if (_escaneado) return;

    setState(() => _escaneado = true);
    cameraController.stop();

    try {
      final qr = CodigoQrReserva.leer(valor);
      if (qr == null) {
        _mostrarError('QR inválido', 'Este código no pertenece al sistema');
        return;
      }

      final reserva = await _reservaService.obtenerReserva(qr.reservaId);
      if (reserva == null) {
        _mostrarError('Error', 'Reserva no encontrada');
        return;
      }

      // El QR solo identifica la reserva; lo que se escribe sale de la BD.
      // Si el QR dice otra cosa, fue alterado: se rechaza.
      final espacioNoCoincide =
          qr.espacioId != null && qr.espacioId != reserva.espacioId;
      final usuarioNoCoincide =
          qr.usuarioId != null && qr.usuarioId != reserva.usuarioId;
      if (espacioNoCoincide || usuarioNoCoincide) {
        _mostrarError(
          'QR inválido',
          'Los datos del código no coinciden con la reserva registrada',
        );
        return;
      }

      final estadoReserva = reserva.estado;

      print("📢 Reserva: ${reserva.id}, Estado: ${estadoReserva.valor}");

      if (reserva.vencidaEn(RelojServidor.ahora())) {
        // Pasó el límite para validar el ingreso: se rechaza y, de paso, se
        // expira (libera el espacio) si nadie lo había hecho aún.
        await _reservaService.expirarReserva(reserva.id);
        _mostrarError(
          'QR vencido',
          'El plazo para ingresar terminó a las '
              '${_formatearHora(reserva.fechaExpiracion.toLocal())}. '
              'La reserva quedó expirada y el espacio se liberó.',
        );
      } else if (estadoReserva == EstadoReserva.activa) {
        await _marcarEntrada(reserva);
      } else if (estadoReserva == EstadoReserva.enCurso) {
        await _marcarSalida(reserva);
      } else {
        _mostrarError(
          'Error',
          'Esta reserva ya no es válida (${_textoEstado(estadoReserva)})',
        );
      }
    } catch (e) {
      print("Error: $e");
      _mostrarError('Error', 'Ocurrió un error al procesar el QR');
    }
  }

  String _textoEstado(EstadoReserva estado) {
    switch (estado) {
      case EstadoReserva.completada:
        return 'completada';
      case EstadoReserva.cancelada:
        return 'cancelada por el usuario';
      case EstadoReserva.canceladaAdmin:
        return 'cancelada por administración';
      case EstadoReserva.expirada:
        return 'expirada';
      case EstadoReserva.activa:
      case EstadoReserva.enCurso:
        return estado.valor;
    }
  }

  Future<void> _marcarEntrada(Reserva reserva) async {
    try {
      final ahora = DateTime.now();

      await _reservaService.registrarEntrada(
        reservaId: reserva.id,
        espacioId: reserva.espacioId,
        usuarioId: reserva.usuarioId,
        ahora: ahora,
      );

      _mostrarExito(
        'ENTRADA REGISTRADA',
        '✅ Acceso autorizado\n\n'
            'Espacio: ${reserva.codigoEspacio} · Sótano ${reserva.sotano}\n'
            'Reserva: ${reserva.id}\n'
            'Hora entrada: ${_formatearHora(ahora)}\n\n'
            '⚠️ El QR del usuario ahora es válido para SALIDA (sin tiempo límite)',
        Colors.green,
      );
    } catch (e) {
      _mostrarError('Error', 'No se pudo registrar la entrada: $e');
    }
  }

  Future<void> _marcarSalida(Reserva reserva) async {
    try {
      final ahora = DateTime.now();

      final horaEntrada = reserva.horaEntrada;
      String tiempoTotal = "Desconocido";
      if (horaEntrada != null) {
        final diferencia = ahora.difference(horaEntrada);
        final horas = diferencia.inHours;
        final minutos = diferencia.inMinutes % 60;
        tiempoTotal = "${horas}h ${minutos}min";
      }

      await _reservaService.registrarSalida(
        reservaId: reserva.id,
        espacioId: reserva.espacioId,
        usuarioId: reserva.usuarioId,
        ahora: ahora,
        tiempoTotal: tiempoTotal,
      );

      _mostrarExito(
        'SALIDA REGISTRADA',
        '✅ Salida autorizada\n\n'
            'Espacio: ${reserva.codigoEspacio} · Sótano ${reserva.sotano}\n'
            'Reserva: ${reserva.id}\n'
            'Hora salida: ${_formatearHora(ahora)}\n'
            'Tiempo total: $tiempoTotal',
        Colors.orange,
      );
    } catch (e) {
      _mostrarError('Error', 'No se pudo registrar la salida: $e');
    }
  }

  String _formatearHora(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  void _mostrarExito(String titulo, String mensaje, Color color) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titulo,
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Text(
          mensaje,
          style: const TextStyle(color: Color(0xFF9AB8D4)),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _escaneado = false);
              cameraController.start();
            },
            child: const Text(
              'Escanear otro',
              style: TextStyle(
                color: Color(0xFF2171E5),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarError(String titulo, String mensaje) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titulo,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Text(
          mensaje,
          style: const TextStyle(color: Color(0xFF9AB8D4)),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _escaneado = false);
              cameraController.start();
            },
            child: const Text(
              'Cerrar',
              style: TextStyle(
                color: Color(0xFF2171E5),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggleTorch() {
    setState(() => _torchOn = !_torchOn);
    cameraController.toggleTorch();
  }

  Widget _instructionStep(
    int number,
    String text1,
    String highlight, [
    String? text2,
  ]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: const Color(0xFF2171E5),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Center(
              child: Text(
                number.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Color(0xFF4A7FA5),
                  fontSize: 10,
                  height: 1.4,
                ),
                children: [
                  TextSpan(text: text1),
                  if (text1.isNotEmpty && !text1.endsWith(' '))
                    const TextSpan(text: ' '),
                  TextSpan(
                    text: highlight,
                    style: const TextStyle(
                      color: Color(0xFFC8DFF5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (text2 != null && text2.isNotEmpty)
                    TextSpan(text: ' $text2'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              // Header
              const Text(
                'Escanear QR',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Verifica el acceso al parqueadero',
                style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 11),
              ),
              const SizedBox(height: 16),
              // Scanner - ocupa espacio real
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 280,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      // MobileScanner ocupando todo el espacio
                      MobileScanner(
                        controller: cameraController,
                        onDetect: (capture) {
                          final barcodes = capture.barcodes;
                          if (!_escaneado && barcodes.isNotEmpty) {
                            final valor = barcodes.first.rawValue;
                            if (valor != null) {
                              _procesarQR(valor);
                            }
                          }
                        },
                      ),
                      // Overlay con grid y línea de escaneo
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                        child: Stack(
                          children: [
                            // Grid overlay
                            Positioned.fill(
                              child: Opacity(
                                opacity: 0.15,
                                child: CustomPaint(painter: GridPainter()),
                              ),
                            ),
                            // Línea de escaneo animada
                            AnimatedBuilder(
                              animation: _scanAnimation,
                              builder: (context, child) {
                                return Positioned(
                                  top: (280 - 2) * _scanAnimation.value,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    height: 2,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          Color(0xFF2171E5),
                                          Color(0xFF2171E5),
                                          Colors.transparent,
                                        ],
                                        stops: [0.0, 0.3, 0.7, 1.0],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(
                                            0xFF2171E5,
                                          ).withOpacity(0.5),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            // Esquinas
                            _buildCorner(Alignment.topLeft, 16),
                            _buildCorner(Alignment.topRight, 16),
                            _buildCorner(Alignment.bottomLeft, 16),
                            _buildCorner(Alignment.bottomRight, 16),
                            // Texto centro
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.qr_code_scanner,
                                    color: Colors.white54,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Apunta la cámara al QR',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.5),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Controles cámara
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _controlButton(
                    icon: Icons.flash_on,
                    isActive: _torchOn,
                    onTap: _toggleTorch,
                  ),
                  const SizedBox(width: 16),
                  _controlButton(
                    icon: Icons.flip_camera_ios,
                    isActive: false,
                    onTap: () => cameraController.switchCamera(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Instrucciones
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF132952),
                  border: Border.all(
                    color: const Color(0xFF2171E5).withOpacity(0.2),
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Color(0xFF5B9BD5),
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Cómo funciona',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _instructionStep(
                      1,
                      'Escanea el QR del estudiante para registrar',
                      'ENTRADA',
                    ),
                    _instructionStep(
                      2,
                      'El QR dejará de tener',
                      'límite de tiempo',
                    ),
                    _instructionStep(
                      3,
                      'Escanea el',
                      'MISMO QR',
                      'para registrar SALIDA',
                    ),
                    _instructionStep(
                      4,
                      'El sistema detecta',
                      'automáticamente',
                      'si es entrada o salida',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCorner(Alignment alignment, double offset) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 18,
        height: 18,
        margin: EdgeInsets.all(offset),
        decoration: BoxDecoration(
          border: alignment == Alignment.topLeft
              ? const Border(
                  top: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                  left: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                )
              : alignment == Alignment.topRight
              ? const Border(
                  top: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                  right: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                )
              : alignment == Alignment.bottomLeft
              ? const Border(
                  bottom: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                  left: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                )
              : const Border(
                  bottom: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                  right: BorderSide(color: Color(0xFF2171E5), width: 2.5),
                ),
          borderRadius: alignment == Alignment.topLeft
              ? const BorderRadius.only(topLeft: Radius.circular(3))
              : alignment == Alignment.topRight
              ? const BorderRadius.only(topRight: Radius.circular(3))
              : alignment == Alignment.bottomLeft
              ? const BorderRadius.only(bottomLeft: Radius.circular(3))
              : const BorderRadius.only(bottomRight: Radius.circular(3)),
        ),
      ),
    );
  }

  Widget _controlButton({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFF2171E5).withOpacity(0.2)
              : const Color(0xFF1A1A2A),
          border: Border.all(
            color: isActive
                ? const Color(0xFF2171E5).withOpacity(0.4)
                : Colors.white.withOpacity(0.08),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: isActive ? const Color(0xFF2171E5) : const Color(0xFF5B9BD5),
          size: 20,
        ),
      ),
    );
  }
}

// Painter para el grid del scanner
class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.4)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    for (double i = 0; i < size.width; i += 25) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double i = 0; i < size.height; i += 25) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
