import 'package:flutter/material.dart';
import 'notificaciones_screen.dart';
import 'configuracion_screen.dart';
import 'ayuda_soporte_screen.dart';

class InicioScreen extends StatefulWidget {
  final Function(int) onNavegar;
  final List<Map<String, dynamic>> notificaciones;
  final int sinLeer;
  final VoidCallback onMarcarLeidas;
  final String nombre;
  final int cuposDisponibles;

  /// Capacidad total (cantidad de espacios que existen).
  final int totalCupos;
  final int reservasActivas;
  final List<Map> historialReservas;

  const InicioScreen({
    super.key,
    required this.onNavegar,
    required this.notificaciones,
    required this.sinLeer,
    required this.onMarcarLeidas,
    required this.nombre,
    required this.cuposDisponibles,
    required this.totalCupos,
    required this.reservasActivas,
    required this.historialReservas,
  });

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  String getSaludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 18) return 'Buenas tardes';
    return 'Buenas noches';
  }

  String getHoraCierre() {
    final ahora = DateTime.now();
    final cierre = DateTime(ahora.year, ahora.month, ahora.day, 22, 0);
    if (ahora.isAfter(cierre)) return 'Cerrado';
    final diferencia = cierre.difference(ahora);
    final horas = diferencia.inHours;
    final minutos = diferencia.inMinutes % 60;
    return 'Cierra ${horas}h ${minutos}min';
  }

  @override
  Widget build(BuildContext context) {
    final porcentaje = widget.totalCupos == 0
        ? 0.0
        : (widget.cuposDisponibles / widget.totalCupos).clamp(0.0, 1.0);
    final hayCupos = widget.cuposDisponibles > 0;
    final saludo = getSaludo();
    final horaCierre = getHoraCierre();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Section
            Container(
              decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
              child: Stack(
                children: [
                  // Glow effects
                  Positioned(
                    top: -60,
                    right: -50,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2171E5).withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -40,
                    left: -30,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A3A8C).withOpacity(0.25),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 40,
                    left: 80,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A5CB0).withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                      child: Column(
                        children: [
                          // Top bar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.15),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.directions_car,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  const Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'GeoPark',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'UTS · PARQUEADERO',
                                        style: TextStyle(
                                          color: Color(0xFF5B9BD5),
                                          fontSize: 8,
                                          letterSpacing: 1.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.settings_outlined,
                                      color: Colors.white,
                                    ),
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            ConfiguracionScreen(),
                                      ),
                                    ),
                                  ),
                                  Stack(
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.notifications_outlined,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          widget.onMarcarLeidas();
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  NotificacionesScreen(
                                                    notificaciones:
                                                        widget.notificaciones,
                                                  ),
                                            ),
                                          );
                                        },
                                      ),
                                      if (widget.sinLeer > 0)
                                        Positioned(
                                          right: 6,
                                          top: 6,
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFFFC107),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '${widget.sinLeer}',
                                              style: const TextStyle(
                                                color: Color(0xFF212121),
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          // Saludo
                          Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$saludo,',
                                    style: const TextStyle(
                                      color: Color(0xFF5B9BD5),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    widget.nombre,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.location_on,
                                        color: Color(0xFF3D6E9E),
                                        size: 12,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'UTS · Bucaramanga',
                                        style: TextStyle(
                                          color: Color(0xFF3D6E9E),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Chips
                          Row(
                            children: [
                              _buildChip(
                                Icons.fiber_manual_record,
                                'En vivo',
                                isLive: true,
                              ),
                              const SizedBox(width: 8),
                              _buildChip(Icons.access_time, horaCierre),
                              const SizedBox(width: 8),
                              _buildChip(Icons.shield_outlined, 'Seguro'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Body - Contenido principal
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tarjeta de disponibilidad
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1A2A),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: hayCupos
                                    ? const Color(0xFF2171E5).withOpacity(0.15)
                                    : Colors.red.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    color: hayCupos
                                        ? const Color(0xFF2171E5)
                                        : Colors.red,
                                    size: 8,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    hayCupos
                                        ? 'Disponible'
                                        : widget.totalCupos == 0
                                        ? 'Sin espacios'
                                        : 'Lleno',
                                    style: TextStyle(
                                      color: hayCupos
                                          ? const Color(0xFF2171E5)
                                          : Colors.red,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (hayCupos)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Text(
                                  'Abierto',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'DISPONIBILIDAD',
                                  style: TextStyle(
                                    color: Color(0xFF3D6E9E),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${widget.cuposDisponibles}',
                                        style: const TextStyle(
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' / ${widget.totalCupos} cupos',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF3D6E9E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2171E5).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.local_parking,
                                color: Color(0xFF2171E5),
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: porcentaje,
                            minHeight: 4,
                            backgroundColor: Colors.white.withOpacity(0.08),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF2171E5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => widget.onNavegar(2),
                                icon: const Icon(
                                  Icons.local_parking,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Reservar espacio',
                                  style: TextStyle(fontSize: 12),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2171E5),
                                  // Sin esto el texto toma el azul del tema y
                                  // no se ve sobre el fondo azul.
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => widget.onNavegar(3),
                                icon: const Icon(
                                  Icons.qr_code,
                                  color: Color(0xFF2171E5),
                                  size: 16,
                                ),
                                label: const Text(
                                  'Mi QR',
                                  style: TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: Color(0xFF2171E5),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ✅ INFO ESTÁTICA (Horario y Ubicación)
                  Row(
                    children: [
                      _infoCard(
                        icon: Icons.access_time,
                        title: 'Horario',
                        value: '6:00 AM - 10:00 PM',
                        subtitle: 'Lunes a Viernes',
                        iconColor: const Color(0xFF2171E5),
                        iconBg: const Color(0xFF2171E5).withOpacity(0.15),
                      ),
                      const SizedBox(width: 10),
                      _infoCard(
                        icon: Icons.location_on,
                        title: 'Ubicación',
                        value: 'Parqueadero UTS',
                        subtitle: 'Edificio F - AkROS',
                        iconColor: const Color(0xFF22C55E),
                        iconBg: const Color(0xFF22C55E).withOpacity(0.15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // ✅ ACCESO RÁPIDO (SOLO FUNCIONALES)
                  const Text(
                    'Acceso rápido',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Mis reservas (funcional)
                  _quickAccessGrid(
                    icon: Icons.calendar_today_outlined,
                    title: 'Mis reservas',
                    subtitle: '${widget.reservasActivas} activas',
                    onTap: () => widget.onNavegar(1),
                    iconColor: const Color(0xFF2171E5),
                    iconBg: const Color(0xFF2171E5).withOpacity(0.15),
                  ),
                  const SizedBox(height: 10),
                  // Código QR (funcional)
                  _quickAccessGrid(
                    icon: Icons.qr_code,
                    title: 'Código QR',
                    subtitle: 'Acceso rápido',
                    onTap: () => widget.onNavegar(3),
                    iconColor: const Color(0xFF22C55E),
                    iconBg: const Color(0xFF22C55E).withOpacity(0.15),
                  ),
                  // Soporte (redirige a AyudaSoporteScreen)
                  const SizedBox(height: 10),
                  _quickAccessGrid(
                    icon: Icons.support_agent_outlined,
                    title: 'Ayuda y soporte',
                    subtitle: 'Preguntas frecuentes',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AyudaSoporteScreen(),
                        ),
                      );
                    },
                    iconColor: const Color(0xFFFB923C),
                    iconBg: const Color(0xFFFB923C).withOpacity(0.15),
                  ),
                  // Actividad reciente (si hay)
                  if (widget.historialReservas.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Actividad reciente',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        TextButton(
                          onPressed: () => widget.onNavegar(1),
                          child: const Text(
                            'Ver todo',
                            style: TextStyle(
                              color: Color(0xFF2171E5),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...widget.historialReservas
                        .take(2)
                        .map((reserva) => _activityItem(reserva)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(IconData icon, String label, {bool isLive = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isLive
            ? const Color(0xFF22C55E).withOpacity(0.15)
            : Colors.white.withOpacity(0.1),
        border: Border.all(
          color: isLive
              ? const Color(0xFF22C55E).withOpacity(0.3)
              : Colors.white.withOpacity(0.1),
        ),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: isLive ? const Color(0xFF22C55E) : const Color(0xFF5B9BD5),
            size: 11,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: isLive ? const Color(0xFF86EFAC) : const Color(0xFFC8DFF5),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Tarjeta de info estática
  Widget _infoCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: iconColor, size: 14),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3D6E9E),
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 9, color: Color(0xFF3D6E9E)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickAccessGrid({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color iconColor,
    required Color iconBg,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF3D6E9E),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF2A2A3D), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _activityItem(Map reserva) {
    final estado = reserva['estado'] ?? '';
    final isCompletada = estado == 'completada';
    final espacio = reserva['codigo'] ?? reserva['espacio'] ?? '?';
    final fecha = reserva['fecha'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isCompletada
                  ? Colors.green.withOpacity(0.1)
                  : Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isCompletada ? Icons.check_circle : Icons.cancel,
              color: isCompletada ? Colors.green : Colors.red,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reserva · Espacio $espacio',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
                Text(
                  fecha,
                  style: const TextStyle(
                    color: Color(0xFF3D6E9E),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isCompletada
                  ? Colors.green.withOpacity(0.1)
                  : Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              isCompletada ? 'Completada' : 'Cancelada',
              style: TextStyle(
                color: isCompletada ? Colors.green : Colors.red,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
