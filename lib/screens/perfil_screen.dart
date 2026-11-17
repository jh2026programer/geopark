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
import '../theme/paleta.dart';
import '../utils/moto.dart';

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
  Color get _verde => context.paleta.exito;
  Color get _rojo => context.paleta.errorTexto;
  Color get _textoSuave => context.paleta.textoTenue;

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

  String get _textoMoto =>
      DatosMoto.texto(_usuario?.marca ?? '', _usuario?.color ?? '');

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
          marca: _usuario?.marca ?? '',
          color: _usuario?.color ?? '',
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
      backgroundColor: context.paleta.fondo,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // Hero Section
            Container(
              decoration: BoxDecoration(color: context.paleta.cabecera),
              child: Stack(
                children: [
                  Positioned(
                    top: -50,
                    right: -50,
                    child: Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        color: context.paleta.primario.withOpacity(0.2),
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
                              Text(
                                'Mi perfil',
                                style: TextStyle(
                                  color: context.paleta.texto,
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
                                      style: TextStyle(
                                        color: context.paleta.texto,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.correo,
                                      style: TextStyle(
                                        color: context.paleta.textoAtenuado,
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
                      color: context.paleta.superficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: context.paleta.texto.withOpacity(0.05),
                      ),
                    ),
                    child: Column(
                      children: [
                        _infoRow(
                          icon: Icons.two_wheeler,
                          iconColor: context.paleta.primarioClaro,
                          label: 'Placa registrada',
                          value: _placa.isEmpty ? 'Sin registrar' : _placa,
                        ),
                        if (_textoMoto.isNotEmpty) ...[
                          Divider(height: 1, color: context.paleta.divisor),
                          _infoRow(
                            icon: Icons.sell_outlined,
                            iconColor: context.paleta.primarioClaro,
                            label: 'Motocicleta',
                            value: _textoMoto,
                          ),
                        ],
                        Divider(height: 1, color: context.paleta.divisor),
                        _infoRow(
                          icon: Icons.badge,
                          iconColor: context.paleta.aviso,
                          label: 'Tipo de usuario',
                          value: '$tipo UTS',
                        ),
                        if (_miembroDesde != null) ...[
                          Divider(height: 1, color: context.paleta.divisor),
                          _infoRow(
                            icon: Icons.calendar_today,
                            iconColor: _verde,
                            label: 'Miembro desde',
                            value: _miembroDesde!,
                          ),
                        ],
                        if (_textoUltima != null) ...[
                          Divider(height: 1, color: context.paleta.divisor),
                          _infoRow(
                            icon: Icons.history,
                            iconColor: context.paleta.morado,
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
                    iconColor: context.paleta.primarioClaro,
                    title: 'Configuración',
                    subtitle: 'Tema, contraseña, permisos e información',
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
                    iconColor: context.paleta.morado,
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
                    iconColor: context.paleta.naranja,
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
      style: TextStyle(
        color: context.paleta.texto,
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
        color: context.paleta.primario.withOpacity(0.2),
        border: Border.all(color: context.paleta.primario.withOpacity(0.35)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            Icons.edit_outlined,
            color: context.paleta.primarioClaro,
            size: 13,
          ),
          const SizedBox(width: 5),
          Text(
            'Editar',
            style: TextStyle(
              color: context.paleta.primarioClaro,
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
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [context.paleta.degradadoA, context.paleta.degradadoB],
      ),
      border: Border.all(
        color: context.paleta.primario.withOpacity(0.5),
        width: 2,
      ),
    ),
    child: Center(
      child: Text(
        inicial,
        style: TextStyle(
          color: context.paleta.sobrePrimario,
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
      color: context.paleta.error.withOpacity(0.1),
      border: Border.all(color: context.paleta.error.withOpacity(0.3)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.block, color: _rojo, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu cuenta está suspendida ${s.textoHasta}',
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Motivo: ${s.motivo}\nPuedes entrar a la app, pero no '
                'reservar. Si crees que es un error, escribe a soporte.',
                style: TextStyle(
                  color: context.paleta.errorClaro,
                  fontSize: 11,
                ),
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
        color: context.paleta.destacada,
        border: Border.all(color: context.paleta.primario.withOpacity(0.2)),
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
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

  Widget _separador() => Container(
    width: 1,
    height: 40,
    color: context.paleta.texto.withOpacity(0.07),
  );

  Widget _statItem(
    IconData icon,
    String value,
    String label, {
    Color? iconColor,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: iconColor ?? context.paleta.primario, size: 15),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: context.paleta.texto,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: _textoSuave, fontSize: 10),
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
                  style: TextStyle(
                    color: _textoSuave,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: TextStyle(
                    color: context.paleta.texto,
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
          color: context.paleta.superficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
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
                    style: TextStyle(
                      color: context.paleta.texto,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(color: _textoSuave, fontSize: 10),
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

  Widget _botonCerrarSesion() => GestureDetector(
    onTap: () => widget.onCerrarSesion(),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: context.paleta.error.withOpacity(0.1),
        border: Border.all(color: context.paleta.error.withOpacity(0.2)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.logout, color: _rojo, size: 16),
          const SizedBox(width: 8),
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
