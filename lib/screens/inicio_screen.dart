import 'dart:async';

import 'package:flutter/material.dart';
import '../config/app_info.dart';
import '../models/horario.dart';
import '../services/configuracion_service.dart';
import '../services/reloj_servidor.dart';
import 'notificaciones_screen.dart';
import 'configuracion_screen.dart';
import 'ayuda_soporte_screen.dart';
import '../theme/paleta.dart';
import '../widgets/logo_geopark.dart';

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

  /// "Cierra en 3h 20min" / "Cerrado" según el horario configurado.
  String getHoraCierre() {
    final falta = ConfiguracionService.horario.faltaParaCerrar(
      RelojServidor.ahora(),
    );
    if (falta == null) return 'Cerrado';
    final horas = falta.inHours;
    final minutos = falta.inMinutes % 60;
    return horas > 0
        ? 'Cierra en ${horas}h ${minutos}min'
        : 'Cierra en ${minutos}min';
  }

  // Horario en vivo (lo cambia el super_admin) y reloj para "cierra en".
  StreamSubscription<HorarioParqueadero>? _horario;
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _horario = ConfiguracionService().escucharHorario().listen((_) {
      if (mounted) setState(() {});
    }, onError: (_) {});
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _horario?.cancel();
    _reloj?.cancel();
    super.dispose();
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
      backgroundColor: context.paleta.fondo,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Section
            Container(
              decoration: BoxDecoration(color: context.paleta.cabecera),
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
                        color: context.paleta.primario.withOpacity(0.18),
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
                        color: context.paleta.degradadoB.withOpacity(0.25),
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
                        color: context.paleta.degradadoA.withOpacity(0.12),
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
                                  const LogoGeoPark(tamano: 36),
                                  const SizedBox(width: 9),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'GeoPark',
                                        style: TextStyle(
                                          color: context.paleta.texto,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'UTS · PARQUEADERO',
                                        style: TextStyle(
                                          color: context.paleta.primarioClaro,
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
                                    icon: Icon(
                                      Icons.settings_outlined,
                                      color: context.paleta.texto,
                                    ),
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const ConfiguracionScreen(),
                                      ),
                                    ),
                                  ),
                                  Stack(
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          Icons.notifications_outlined,
                                          color: context.paleta.texto,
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
                                            decoration: BoxDecoration(
                                              color: context.paleta.aviso,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '${widget.sinLeer}',
                                              style: TextStyle(
                                                color: context
                                                    .paleta
                                                    .sobrePrimario,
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
                                    style: TextStyle(
                                      color: context.paleta.primarioClaro,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    widget.nombre,
                                    style: TextStyle(
                                      color: context.paleta.texto,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on,
                                        color: context.paleta.textoTenue,
                                        size: 12,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'UTS · Bucaramanga',
                                        style: TextStyle(
                                          color: context.paleta.textoTenue,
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
                          // Chips (bajan de línea si no caben: "Cierra en
                          // 11h 19min" desbordaba la pantalla).
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _buildChip(
                                Icons.fiber_manual_record,
                                'En vivo',
                                isLive: true,
                              ),
                              _buildChip(Icons.access_time, horaCierre),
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
                      color: context.paleta.superficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: context.paleta.texto.withOpacity(0.05),
                      ),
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
                                    ? context.paleta.primario.withOpacity(0.15)
                                    : Colors.red.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    color: hayCupos
                                        ? context.paleta.primario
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
                                          ? context.paleta.primario
                                          : Colors.red,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Según el horario configurado (no fijo).
                            Builder(
                              builder: (context) {
                                final abierto = ConfiguracionService.horario
                                    .abiertoEn(RelojServidor.ahora());
                                final color = abierto
                                    ? context.paleta.exito
                                    : context.paleta.errorTexto;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    abierto ? 'Abierto' : 'Cerrado',
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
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
                                Text(
                                  'DISPONIBILIDAD',
                                  style: TextStyle(
                                    color: context.paleta.textoTenue,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${widget.cuposDisponibles}',
                                        style: TextStyle(
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          color: context.paleta.texto,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' / ${widget.totalCupos} cupos',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: context.paleta.textoTenue,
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
                                color: context.paleta.primario.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.local_parking,
                                color: context.paleta.primario,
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
                            backgroundColor: context.paleta.texto.withOpacity(
                              0.08,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.paleta.primario,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => widget.onNavegar(2),
                                icon: Icon(
                                  Icons.local_parking,
                                  color: context.paleta.sobrePrimario,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Reservar espacio',
                                  style: TextStyle(fontSize: 12),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: context.paleta.primario,
                                  // Sin esto el texto toma el azul del tema y
                                  // no se ve sobre el fondo azul.
                                  foregroundColor: context.paleta.sobrePrimario,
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
                                icon: Icon(
                                  Icons.qr_code,
                                  color: context.paleta.primario,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Mi QR',
                                  style: TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: context.paleta.primario,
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
                        value: ConfiguracionService.horario.textoHoras,
                        subtitle: ConfiguracionService.horario.textoDias,
                        iconColor: context.paleta.primario,
                        iconBg: context.paleta.primario.withOpacity(0.15),
                      ),
                      const SizedBox(width: 10),
                      _infoCard(
                        icon: Icons.location_on,
                        title: 'Ubicación',
                        value: 'Parqueadero UTS',
                        subtitle: AppInfo.lugarParqueadero,
                        iconColor: context.paleta.exito,
                        iconBg: context.paleta.exito.withOpacity(0.15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // ✅ ACCESO RÁPIDO (SOLO FUNCIONALES)
                  Text(
                    'Acceso rápido',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: context.paleta.texto,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Mis reservas (funcional)
                  _quickAccessGrid(
                    icon: Icons.calendar_today_outlined,
                    title: 'Mis reservas',
                    subtitle: '${widget.reservasActivas} activas',
                    onTap: () => widget.onNavegar(1),
                    iconColor: context.paleta.primario,
                    iconBg: context.paleta.primario.withOpacity(0.15),
                  ),
                  const SizedBox(height: 10),
                  // Código QR (funcional)
                  _quickAccessGrid(
                    icon: Icons.qr_code,
                    title: 'Código QR',
                    subtitle: 'Acceso rápido',
                    onTap: () => widget.onNavegar(3),
                    iconColor: context.paleta.exito,
                    iconBg: context.paleta.exito.withOpacity(0.15),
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
                          builder: (context) => const AyudaSoporteScreen(),
                        ),
                      );
                    },
                    iconColor: context.paleta.naranja,
                    iconBg: context.paleta.naranja.withOpacity(0.15),
                  ),
                  // Actividad reciente (si hay)
                  if (widget.historialReservas.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Actividad reciente',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: context.paleta.texto,
                          ),
                        ),
                        TextButton(
                          onPressed: () => widget.onNavegar(1),
                          child: Text(
                            'Ver todo',
                            style: TextStyle(
                              color: context.paleta.primario,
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
            ? context.paleta.exito.withOpacity(0.15)
            : context.paleta.texto.withOpacity(0.1),
        border: Border.all(
          color: isLive
              ? context.paleta.exito.withOpacity(0.3)
              : context.paleta.texto.withOpacity(0.1),
        ),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isLive ? context.paleta.exito : context.paleta.primarioClaro,
            size: 11,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: isLive
                  ? context.paleta.exitoTexto
                  : context.paleta.textoClaro,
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
          color: context.paleta.superficie,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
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
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.paleta.textoTenue,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: context.paleta.texto,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 9, color: context.paleta.textoTenue),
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
          color: context.paleta.superficie,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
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
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: context.paleta.texto,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: context.paleta.textoTenue,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.paleta.divisor, size: 16),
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
        color: context.paleta.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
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
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: context.paleta.texto,
                    fontSize: 12,
                  ),
                ),
                Text(
                  fecha,
                  style: TextStyle(
                    color: context.paleta.textoTenue,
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
