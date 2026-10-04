import 'dart:async';

import 'package:flutter/material.dart';
import '../utils/correo_institucional.dart';
import '../models/reserva.dart';
import '../models/suspension.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../services/suspension_service.dart';
import '../services/usuario_service.dart';
import 'configuracion_screen.dart';
import 'editar_perfil_screen.dart';
import 'notificaciones_screen.dart';
import 'ayuda_soporte_screen.dart';

class PerfilScreen extends StatefulWidget {
  final String nombre;
  final String correo;
  final String placa;
  final List<Map<String, dynamic>> notificaciones;
  final VoidCallback onCerrarSesion;

  /// Recibe el nombre completo, el nombre corto (saludo de Inicio) y la
  /// placa después de editar el perfil.
  final void Function(String nombre, String nombreCorto, String placa)
  onActualizar;

  const PerfilScreen({
    super.key,
    required this.nombre,
    required this.correo,
    required this.placa,
    required this.notificaciones,
    required this.onCerrarSesion,
    required this.onActualizar,
  });

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  static const _verde = Color(0xFF22C55E);
  static const _rojo = Color(0xFFF87171);
  static const _textoSuave = Color(0xFF3D6E9E);

  int _total = 0;
  int _completadas = 0;
  int _vencidas = 0;
  Reserva? _ultima;
  Usuario? _usuario;
  Suspension? _suspension;
  String _nombre = '';
  String _placa = '';

  final _authService = AuthService();
  final _usuarioService = UsuarioService();
  final _reservaService = ReservaService();
  final _suspensionService = SuspensionService();
  StreamSubscription<Suspension?>? _suscripcionSuspension;

  @override
  void initState() {
    super.initState();
    _nombre = widget.nombre;
    _placa = widget.placa;
    _cargarEstadisticas();
    _cargarDatosActualizados();
    final uid = _authService.usuarioActual?.uid;
    if (uid != null) {
      _suscripcionSuspension = _suspensionService
          .escucharSuspensionDe(uid)
          .listen((s) {
            if (mounted) setState(() => _suspension = s);
          }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _suscripcionSuspension?.cancel();
    super.dispose();
  }

  Future<void> _cargarDatosActualizados() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    try {
      final usuario = await _usuarioService.obtenerUsuario(userId);
      if (usuario != null && mounted) {
        setState(() {
          _usuario = usuario;
          _nombre = usuario.nombre.isNotEmpty ? usuario.nombre : widget.nombre;
          _placa = usuario.placa.isNotEmpty ? usuario.placa : widget.placa;
        });
      }
    } catch (e) {
      debugPrint("Error cargando datos actualizados: $e");
    }
  }

  Future<void> _cargarEstadisticas() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    try {
      final reservas = await _reservaService.obtenerReservasDeUsuario(userId);
      reservas.sort((a, b) => a.fechaReserva.compareTo(b.fechaReserva));
      if (!mounted) return;
      setState(() {
        _total = reservas.length;
        _completadas = reservas
            .where((r) => r.estado == EstadoReserva.completada)
            .length;
        _vencidas = reservas
            .where((r) => r.estado == EstadoReserva.expirada)
            .length;
        _ultima = reservas.isEmpty ? null : reservas.last;
      });
    } catch (e) {
      debugPrint("Error cargando estadísticas: $e");
    }
  }

  static const _meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  String? get _miembroDesde {
    final fecha =
        _usuario?.fechaRegistro ??
        _authService.usuarioActual?.metadata.creationTime;
    if (fecha == null) return null;
    final mes = _meses[fecha.month - 1];
    return '${mes[0].toUpperCase()}${mes.substring(1)} de ${fecha.year}';
  }

  static String _textoEstado(EstadoReserva estado) => switch (estado) {
    EstadoReserva.activa => 'Activa',
    EstadoReserva.enCurso => 'En curso',
    EstadoReserva.completada => 'Completada',
    EstadoReserva.cancelada => 'Cancelada',
    EstadoReserva.canceladaAdmin => 'Cancelada por administración',
    EstadoReserva.expirada => 'Vencida',
  };

  String? get _textoUltima {
    final r = _ultima;
    if (r == null) return null;
    final f = r.fechaReserva.toLocal();
    return '${f.day} de ${_meses[f.month - 1]} · ${r.codigoEspacio} · '
        '${_textoEstado(r.estado)}';
  }

  bool get _suspendida =>
      _suspension?.vigenteEn(RelojServidor.ahora()) ?? false;

  void _actualizarPerfil(String nombre, String nombreCorto, String placa) {
    setState(() {
      _nombre = nombre;
      _placa = placa;
    });
    // Para que Inicio (saludo) también muestre el nombre nuevo.
    widget.onActualizar(nombre, nombreCorto, placa);
    _cargarDatosActualizados();
  }

  void _abrirEditar() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditarPerfilScreen(
          nombre: _nombre,
          nombres: _usuario?.nombres ?? '',
          apellidos: _usuario?.apellidos ?? '',
          correo: widget.correo,
          placa: _placa,
          onGuardar: _actualizarPerfil,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inicial = _nombre.isNotEmpty ? _nombre[0].toUpperCase() : 'U';
    final tipo = CorreoInstitucional.tipo(widget.correo)?.etiqueta ?? 'Usuario';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // Hero Section
            Container(
              decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
              child: Stack(
                children: [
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
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                              _botonEditar(),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              _avatar(inicial),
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
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        _chip(Icons.school, tipo, _verde),
                                        _suspendida
                                            ? _chip(
                                                Icons.block,
                                                'Cuenta suspendida',
                                                _rojo,
                                              )
                                            : _chip(
                                                Icons.verified_user,
                                                'Cuenta activa',
                                                _verde,
                                              ),
                                      ],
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
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
              child: Column(
                children: [
                  if (_suspendida) ...[
                    _avisoSuspension(_suspension!),
                    const SizedBox(height: 14),
                  ],
                  _tarjetaEstadisticas(),
                  const SizedBox(height: 16),
                  _titulo('Mi cuenta'),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1A2A),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: Column(
                      children: [
                        _infoRow(
                          icon: Icons.two_wheeler,
                          iconColor: const Color(0xFF5B9BD5),
                          label: 'Placa registrada',
                          value: _placa.isEmpty ? 'Sin registrar' : _placa,
                        ),
                        const Divider(height: 1, color: Color(0xFF2A2A3D)),
                        _infoRow(
                          icon: Icons.badge,
                          iconColor: const Color(0xFFF59E0B),
                          label: 'Tipo de usuario',
                          value: '$tipo UTS',
                        ),
                        if (_miembroDesde != null) ...[
                          const Divider(height: 1, color: Color(0xFF2A2A3D)),
                          _infoRow(
                            icon: Icons.calendar_today,
                            iconColor: _verde,
                            label: 'Miembro desde',
                            value: _miembroDesde!,
                          ),
                        ],
                        if (_textoUltima != null) ...[
                          const Divider(height: 1, color: Color(0xFF2A2A3D)),
                          _infoRow(
                            icon: Icons.history,
                            iconColor: const Color(0xFFA78BFA),
                            label: 'Última reserva',
                            value: _textoUltima!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _titulo('Opciones'),
                  const SizedBox(height: 10),
                  _menuItem(
                    icon: Icons.settings,
                    iconColor: const Color(0xFF5B9BD5),
                    title: 'Configuración',
                    subtitle: 'Contraseña, permisos e información de la app',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ConfiguracionScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  _menuItem(
                    icon: Icons.notifications_none,
                    iconColor: const Color(0xFFA78BFA),
                    title: 'Notificaciones',
                    subtitle: 'Avisos de tus reservas',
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
                  _menuItem(
                    icon: Icons.help_outline,
                    iconColor: const Color(0xFFFB923C),
                    title: 'Ayuda y soporte',
                    subtitle: 'Guía de uso, preguntas frecuentes y contacto',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AyudaSoporteScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _botonCerrarSesion(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Piezas ------------------------------------------------------------

  Widget _titulo(String texto) => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      texto,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _botonEditar() => GestureDetector(
    onTap: _abrirEditar,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF2171E5).withOpacity(0.2),
        border: Border.all(color: const Color(0xFF2171E5).withOpacity(0.35)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        children: [
          Icon(Icons.edit_outlined, color: Color(0xFF5B9BD5), size: 13),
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
  );

  Widget _avatar(String inicial) => Container(
    width: 60,
    height: 60,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1A5CB0), Color(0xFF0D2D6E)],
      ),
      border: Border.all(
        color: const Color(0xFF2171E5).withOpacity(0.5),
        width: 2,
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

  Widget _chip(IconData icono, String texto, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withOpacity(0.15),
      border: Border.all(color: color.withOpacity(0.3)),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, color: color, size: 11),
        const SizedBox(width: 4),
        Text(
          texto,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  Widget _avisoSuspension(Suspension s) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFEF4444).withOpacity(0.1),
      border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.3)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.block, color: _rojo, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu cuenta está suspendida ${s.textoHasta}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Motivo: ${s.motivo}\nPuedes entrar a la app, pero no '
                'reservar. Si crees que es un error, escribe a soporte.',
                style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tarjetaEstadisticas() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF132952),
        border: Border.all(color: const Color(0xFF2171E5).withOpacity(0.2)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _statItem(Icons.local_parking, '$_total', 'Reservas'),
              _separador(),
              _statItem(
                Icons.check_circle_outline,
                '$_completadas',
                'Completadas',
                iconColor: _verde,
              ),
              _separador(),
              _statItem(
                Icons.timer_off_outlined,
                '$_vencidas',
                'Vencidas',
                iconColor: _vencidas > 0 ? _rojo : null,
              ),
            ],
          ),
          if (_vencidas > 0) ...[
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Una reserva vence cuando no validas el QR a tiempo; el '
                'espacio queda libre para otros. Si no vas a llegar, '
                'cancélala.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textoSuave, fontSize: 10),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _separador() =>
      Container(width: 1, height: 40, color: Colors.white.withOpacity(0.07));

  Widget _statItem(
    IconData icon,
    String value,
    String label, {
    Color? iconColor,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: iconColor ?? const Color(0xFF2171E5), size: 15),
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
            style: const TextStyle(color: _textoSuave, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.15),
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
                    color: _textoSuave,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 1),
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
                color: iconColor.withOpacity(0.15),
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
                    style: const TextStyle(color: _textoSuave, fontSize: 10),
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

  Widget _botonCerrarSesion() => GestureDetector(
    onTap: () => widget.onCerrarSesion(),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withOpacity(0.1),
        border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.2)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.logout, color: _rojo, size: 16),
          SizedBox(width: 8),
          Text(
            'Cerrar sesión',
            style: TextStyle(
              color: _rojo,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
