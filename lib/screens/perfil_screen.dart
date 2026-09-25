import 'package:flutter/material.dart';
import '../models/reserva.dart';
import '../services/auth_service.dart';
import '../services/reserva_service.dart';
import '../services/usuario_service.dart';
import 'configuracion_screen.dart';
import 'editar_perfil_screen.dart';
import 'notificaciones_screen.dart';
import 'ayuda_soporte_screen.dart';

class PerfilScreen extends StatefulWidget {
  final String nombre;
  final String correo;
  final String placa;
  final String? fotoUrl;
  final List<Map<String, dynamic>> notificaciones;
  final VoidCallback onCerrarSesion;
  final Function(String, String, String?) onActualizar;

  const PerfilScreen({
    super.key,
    required this.nombre,
    required this.correo,
    required this.placa,
    this.fotoUrl,
    required this.notificaciones,
    required this.onCerrarSesion,
    required this.onActualizar,
  });

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  int _totalReservas = 0;
  int _reservasCompletadas = 0; // ✅ Nueva variable para completadas
  int _reservasEsteMes = 0;
  double _calificacion = 0.0; // ✅ Calificación dinámica
  bool _isLoading = true;
  String _nombre = '';
  String _placa = '';
  String? _fotoUrl;
  final _authService = AuthService();
  final _usuarioService = UsuarioService();
  final _reservaService = ReservaService();

  @override
  void initState() {
    super.initState();
    _nombre = widget.nombre;
    _placa = widget.placa;
    _fotoUrl = widget.fotoUrl;
    _cargarEstadisticas();
    _cargarDatosActualizados();
  }

  Future<void> _cargarDatosActualizados() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    try {
      final usuario = await _usuarioService.obtenerUsuario(userId);
      if (usuario != null) {
        setState(() {
          _nombre = usuario.nombre.isNotEmpty ? usuario.nombre : widget.nombre;
          _placa = usuario.placa.isNotEmpty ? usuario.placa : widget.placa;
          _fotoUrl = usuario.fotoUrl;
        });
      }
    } catch (e) {
      print("Error cargando datos actualizados: $e");
    }
  }

  Future<void> _cargarEstadisticas() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    setState(() => _isLoading = true);

    try {
      final reservas = await _reservaService.obtenerReservasDeUsuario(userId);

      if (reservas.isNotEmpty) {
        final ahora = DateTime.now();
        final mesActual = ahora.month;
        final yearActual = ahora.year;

        int total = 0;
        int completadas = 0; // ✅ Contar completadas
        int esteMes = 0;

        for (final reserva in reservas) {
          total++;

          // ✅ Contar reservas completadas
          if (reserva.estado == EstadoReserva.completada) {
            completadas++;
          }

          final fecha = reserva.fechaReserva;
          if (fecha.month == mesActual && fecha.year == yearActual) {
            esteMes++;
          }
        }

        // ✅ Calcular calificación (tasa de éxito * 5)
        double calificacion = total > 0 ? (completadas / total) * 5 : 0.0;
        calificacion = double.parse(
          calificacion.toStringAsFixed(1),
        ); // 1 decimal

        setState(() {
          _totalReservas = total;
          _reservasCompletadas = completadas; // ✅ Guardar completadas
          _reservasEsteMes = esteMes;
          _calificacion = calificacion;
        });
      }
    } catch (e) {
      print("Error cargando estadísticas: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String getMesMiembro() {
    final fechaRegistro = _authService.usuarioActual?.metadata.creationTime;
    if (fechaRegistro != null) {
      const meses = [
        'Enero',
        'Febrero',
        'Marzo',
        'Abril',
        'Mayo',
        'Junio',
        'Julio',
        'Agosto',
        'Septiembre',
        'Octubre',
        'Noviembre',
        'Diciembre',
      ];
      return '${meses[fechaRegistro.month - 1]} ${fechaRegistro.year}';
    }
    return 'Enero 2026';
  }

  void _actualizarPerfil(
    String nuevoNombre,
    String nuevaPlaca,
    String? nuevaFotoUrl,
  ) {
    setState(() {
      _nombre = nuevoNombre;
      _placa = nuevaPlaca;
      if (nuevaFotoUrl != null) _fotoUrl = nuevaFotoUrl;
    });
  }

  @override
  Widget build(BuildContext context) {
    final inicial = _nombre.isNotEmpty ? _nombre[0].toUpperCase() : 'U';
    final mesMiembro = getMesMiembro();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // Hero Section
            Container(
              height: 240,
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
                        color: const Color(0xFF2171E5).withOpacity(0.2),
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
                        color: const Color(0xFF0A3A8C).withOpacity(0.3),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  // Content
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Mi perfil',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => EditarPerfilScreen(
                                        nombre: _nombre,
                                        correo: widget.correo,
                                        placa: _placa,
                                        fotoUrl: _fotoUrl,
                                        onGuardar: _actualizarPerfil,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF2171E5,
                                    ).withOpacity(0.2),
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
                                        Icons.edit_outlined,
                                        color: Color(0xFF5B9BD5),
                                        size: 13,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Editar',
                                        style: TextStyle(
                                          color: Color(0xFF5B9BD5),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          // Avatar and info
                          Row(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF1A5CB0),
                                      Color(0xFF0D2D6E),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF2171E5,
                                    ).withOpacity(0.5),
                                    width: 2,
                                  ),
                                ),
                                child: ClipOval(
                                  child: _fotoUrl != null
                                      ? Image.network(
                                          _fotoUrl!,
                                          fit: BoxFit.cover,
                                          width: 60,
                                          height: 60,
                                          errorBuilder: (_, __, ___) =>
                                              _avatarPlaceholder(inicial),
                                        )
                                      : _avatarPlaceholder(inicial),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _nombre,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.correo,
                                      style: const TextStyle(
                                        color: Color(0xFF4A7FA5),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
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
                                            Icons.school,
                                            color: Color(0xFF22C55E),
                                            size: 10,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'Estudiante activo',
                                            style: TextStyle(
                                              color: Color(0xFF22C55E),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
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
                children: [
                  // Stats Card (con calificación dinámica)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF132952),
                      border: Border.all(
                        color: const Color(0xFF2171E5).withOpacity(0.2),
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        _statItem(
                          Icons.local_parking,
                          '$_totalReservas',
                          'Reservas totales',
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.white.withOpacity(0.07),
                        ),
                        _statItem(
                          Icons.calendar_today,
                          '$_reservasEsteMes',
                          'Este mes',
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.white.withOpacity(0.07),
                        ),
                        // ✅ Calificación dinámica
                        _statItem(
                          Icons.star,
                          _calificacion > 0 ? _calificacion.toString() : 'N/A',
                          'Calificación',
                          iconColor: _calificacion >= 4
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF3D6E9E),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Información del vehículo
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Información del vehículo',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1A2A),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: Column(
                      children: [
                        _infoRow(
                          icon: Icons.two_wheeler,
                          iconBg: Colors.blue.withOpacity(0.2),
                          iconColor: const Color(0xFF5B9BD5),
                          label: 'Placa registrada',
                          value: _placa.isEmpty ? 'Sin registrar' : _placa,
                        ),
                        const Divider(height: 1, color: Color(0xFF2A2A3D)),
                        _infoRow(
                          icon: Icons.calendar_today,
                          iconBg: const Color(0xFF22C55E).withOpacity(0.15),
                          iconColor: const Color(0xFF22C55E),
                          label: 'Miembro desde',
                          value: mesMiembro,
                        ),
                        const Divider(height: 1, color: Color(0xFF2A2A3D)),
                        _infoRow(
                          icon: Icons.badge,
                          iconBg: const Color(0xFFF59E0B).withOpacity(0.1),
                          iconColor: const Color(0xFFF59E0B),
                          label: 'Tipo de usuario',
                          value: 'Estudiante UTS',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Configuración
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Configuración',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Ajustes de cuenta
                  _menuItem(
                    icon: Icons.settings,
                    iconBg: Colors.blue.withOpacity(0.15),
                    iconColor: const Color(0xFF5B9BD5),
                    title: 'Ajustes de cuenta',
                    subtitle: 'Contraseña, datos personales',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ConfiguracionScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  // Notificaciones
                  _menuItem(
                    icon: Icons.notifications_none,
                    iconBg: const Color(0xFF8B5CF6).withOpacity(0.15),
                    iconColor: const Color(0xFFA78BFA),
                    title: 'Notificaciones',
                    subtitle: 'Alertas y recordatorios',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => NotificacionesScreen(
                          notificaciones: widget.notificaciones,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  // Ayuda y soporte
                  _menuItem(
                    icon: Icons.headset_mic,
                    iconBg: const Color(0xFFFB923C).withOpacity(0.1),
                    iconColor: const Color(0xFFFB923C),
                    title: 'Ayuda y soporte',
                    subtitle: 'Chat, preguntas frecuentes',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AyudaSoporteScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Cerrar sesión
                  GestureDetector(
                    onTap: () => widget.onCerrarSesion(),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withOpacity(0.1),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withOpacity(0.2),
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.logout,
                            color: Color(0xFFF87171),
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Cerrar sesión',
                            style: TextStyle(
                              color: Color(0xFFF87171),
                              fontSize: 12,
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
      ),
    );
  }

  Widget _avatarPlaceholder(String inicial) {
    return Container(
      width: 60,
      height: 60,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A5CB0), Color(0xFF0D2D6E)],
        ),
      ),
      child: Center(
        child: Text(
          inicial,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  // ✅ statItem con color opcional
  Widget _statItem(
    IconData icon,
    String value,
    String label, {
    Color? iconColor,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: iconColor ?? const Color(0xFF2171E5), size: 14),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF3D6E9E), fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF3D6E9E),
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: iconColor, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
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
}
