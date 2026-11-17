import 'dart:async';
import 'package:flutter/material.dart';
import '../models/espacio.dart';
import '../models/horario.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/configuracion_service.dart';
import '../services/espacio_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../services/usuario_service.dart';
import 'admin_reservas_screen.dart';
import 'admin_qr_screen.dart';
import 'centro_control_screen.dart';
import 'gestion_screen.dart';
import 'operacion_screen.dart';
import 'reportes_screen.dart';
import '../widgets/selector_tema.dart';
import '../theme/paleta.dart';
import '../widgets/logo_geopark.dart';

class AdminHomePage extends StatefulWidget {
  final VoidCallback onCerrarSesion;
  const AdminHomePage({super.key, required this.onCerrarSesion});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  int _espaciosLibres = 0;
  int _espaciosOcupados = 0;
  int _reservasHoy = 0;
  int _reservasVigentes = 0;
  // Capacidad = cantidad de nodos en `espacios/`.
  int _totalEspacios = 0;
  bool _isLoading = true;

  final List<StreamSubscription> _listeners = [];
  final _authService = AuthService();
  final _espacioService = EspacioService();
  final _reservaService = ReservaService();
  final _usuarioService = UsuarioService();
  Timer? _timerVencidas;

  /// Revisión puntual justo cuando vence la próxima reserva (así el panel
  /// la libera en 1–2 s en vez de esperar la revisión periódica).
  Timer? _timerProximoVencimiento;

  /// Las secciones de gestión (cuentas, espacios) solo se muestran al
  /// super_admin; es el mismo panel de admin.
  bool _esSuperAdmin = false;
  bool _rolCargado = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConfiguracionService.iniciar();
    _cargarRol();
    _inicializarEspaciosSiNoExisten();
    _iniciarListeners();
    // Expiración perezosa: mientras el panel admin esté abierto (normalmente
    // en la entrada del parqueadero) se revisan las reservas vencidas cada
    // 30 s, aunque ningún usuario abra la app.
    _revisarVencidas();
    _timerVencidas = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _revisarVencidas(),
    );
  }

  /// Con la pantalla apagada Android pausa la app (y el temporizador); al
  /// volver se revisa de inmediato.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _revisarVencidas();
  }

  Future<void> _revisarVencidas() async {
    try {
      final espacios = await _espacioService.obtenerEspacios();
      final expiradas = await _reservaService.expirarVencidas(espacios);
      if (expiradas > 0) {
        print("⏰ $expiradas reserva(s) vencida(s) expirada(s)");
      }
    } catch (e) {
      print("❌ Error revisando vencidas: $e");
    }
  }

  Future<void> _cargarRol() async {
    final uid = _authService.usuarioActual?.uid;
    if (uid == null) return;
    try {
      final rol = await _usuarioService.obtenerRol(uid);
      if (mounted) {
        setState(() {
          _esSuperAdmin = rol == RolUsuario.superAdmin;
          _rolCargado = true;
        });
      }
      if (rol == RolUsuario.superAdmin) {
        // Si nunca se configuró el horario, se guarda el de por defecto.
        ConfiguracionService().asegurarHorario().catchError(
          (e) => debugPrint('No se pudo crear el horario: $e'),
        );
      }
    } catch (e) {
      print("❌ Error leyendo el rol: $e");
      if (mounted) setState(() => _rolCargado = true);
    }
  }

  Future<void> _inicializarEspaciosSiNoExisten() async {
    try {
      if (!await _espacioService.existenEspacios()) {
        // Solo con `espacios/` vacío: distribución inicial del edificio.
        // Las reglas solo permiten crear espacios al super_admin; para un
        // admin normal esto falla y se registra en el log.
        print("🟢 Inicializando espacios (2 sótanos × 100)...");
        await _espacioService.crearEspaciosIniciales();
        print("✅ Espacios creados");
      }
    } catch (e) {
      print("❌ No se pudieron crear los espacios iniciales: $e");
    }
  }

  Future<void> _actualizarStats() async {
    if (!mounted) return;

    try {
      // "Hoy" en hora de Colombia: antes se comparaba el texto de la fecha
      // escrito por el celular que reservó, que no coincide si ese celular
      // tiene otra zona horaria, y las reservas activas de antes de la
      // medianoche dejaban de contarse.
      final hoy = HorarioParqueadero.enColombia(RelojServidor.ahora());

      // Ambas lecturas se lanzan en paralelo.
      final espaciosFuture = _espacioService.obtenerEspacios();
      final reservasFuture = _reservaService.obtenerReservas();
      final espacios = await espaciosFuture;
      final reservas = await reservasFuture;

      int libres = 0, ocupados = 0;
      int reservasHoyCount = 0;
      int vigentes = 0;

      // Manejar espacios
      // Los espacios fuera de servicio no cuentan en la capacidad.
      final enServicio = espacios.where((e) => !e.fueraDeServicio).toList();
      for (final espacio in enServicio) {
        if (espacio.estado == EstadoEspacio.disponible) {
          libres++;
        } else if (espacio.estado == EstadoEspacio.ocupado) {
          ocupados++;
        }
      }

      for (final reserva in reservas) {
        if (reserva.estaVigente) vigentes++;
        final dia = HorarioParqueadero.enColombia(reserva.fechaReserva);
        if (dia.year == hoy.year &&
            dia.month == hoy.month &&
            dia.day == hoy.day) {
          reservasHoyCount++;
        }
      }

      print(
        "📊 FINAL - Libres: $libres, Ocupados: $ocupados, ReservasHoy: $reservasHoyCount",
      );

      if (mounted) {
        setState(() {
          _espaciosLibres = libres;
          _espaciosOcupados = ocupados;
          _reservasHoy = reservasHoyCount;
          _reservasVigentes = vigentes;
          _totalEspacios = enServicio.length;
          _isLoading = false;
        });
      }
    } catch (e) {
      print("❌ Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _programarProximoVencimiento(List<Espacio> espacios) {
    _timerProximoVencimiento?.cancel();
    final ahora = RelojServidor.ahora();
    DateTime? proximo;
    for (final e in espacios) {
      final vence = e.expiraEn;
      if (e.estado != EstadoEspacio.reservado || vence == null) continue;
      if (proximo == null || vence.isBefore(proximo)) proximo = vence;
    }
    if (proximo == null) return;
    // Un segundo de margen para que el servidor ya lo considere vencido.
    var espera = proximo.difference(ahora) + const Duration(seconds: 1);
    if (espera.isNegative) espera = Duration.zero;
    _timerProximoVencimiento = Timer(espera, _revisarVencidas);
  }

  void _iniciarListeners() {
    _listeners.add(
      _espacioService.escucharEspacios().listen((espacios) {
        _programarProximoVencimiento(espacios);
        _actualizarStats();
      }),
    );
    _listeners.add(
      _reservaService.escucharReservas().listen((_) => _actualizarStats()),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerVencidas?.cancel();
    _timerProximoVencimiento?.cancel();
    for (final listener in _listeners) {
      listener.cancel();
    }
    super.dispose();
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  void _cerrarSesionReal() {
    print("🟢 Admin cerrando sesión...");
    // Mismo cierre para todos los roles (main.dart).
    widget.onCerrarSesion();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = _esSuperAdmin
        ? [
            // Super_admin: Centro de control · Operación · Reportes · Gestión.
            CentroControlScreen(
              onCerrarSesion: _cerrarSesionReal,
              onIrA: (destino) => _onItemTapped(switch (destino) {
                DestinoPanel.operacion => 1,
                DestinoPanel.reportes => 2,
                DestinoPanel.gestion => 3,
              }),
            ),
            const OperacionScreen(),
            const ReportesScreen(completo: true),
            const GestionScreen(),
          ]
        : [
            // Admin: Inicio · Reservas · Escanear · Reporte del día.
            AdminInicioScreen(
              key: ValueKey(
                'admin_inicio_${_reservasHoy}_${_reservasVigentes}_$_espaciosLibres',
              ),
              onCerrarSesion: _cerrarSesionReal,
              espaciosLibres: _espaciosLibres,
              espaciosOcupados: _espaciosOcupados,
              reservasHoy: _reservasHoy,
              reservasVigentes: _reservasVigentes,
              totalEspacios: _totalEspacios,
              isLoading: _isLoading,
              onNavegar: _onItemTapped,
            ),
            const AdminReservasScreen(),
            const AdminQRScreen(),
            const ReportesScreen(completo: false),
          ];

    return WillPopScope(
      onWillPop: () async {
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return false;
        } else {
          final shouldPop = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: context.paleta.superficie,
              title: Text(
                'Salir de la app',
                style: TextStyle(color: context.paleta.texto),
              ),
              content: Text(
                '¿Estás seguro que deseas salir?',
                style: TextStyle(color: context.paleta.textoSecundario),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(color: context.paleta.textoTenue),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Salir',
                    style: TextStyle(color: context.paleta.sobrePrimario),
                  ),
                ),
              ],
            ),
          );
          return shouldPop ?? false;
        }
      },
      child: Scaffold(
        backgroundColor: context.paleta.fondo,
        body: _rolCargado
            ? pages[_selectedIndex]
            : const Center(child: CircularProgressIndicator()),
        // ✅ MENÚ DE NAVEGACIÓN REDISEÑADO - Mismo estilo que usuario
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          type: BottomNavigationBarType.fixed,
          backgroundColor:
              context.paleta.superficie, // Fondo oscuro que contrasta
          selectedItemColor:
              context.paleta.primario, // Azul brillante para el seleccionado
          unselectedItemColor: context.paleta.esOscura
              ? context.paleta.primarioClaro
              : context.paleta.textoTenue, // Azul claro para los demás
          elevation: 0, // Sin sombra
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 10,
          ),
          items: _esSuperAdmin
              ? const [
                  BottomNavigationBarItem(
                    icon: Icon(Icons.space_dashboard_outlined),
                    activeIcon: Icon(Icons.space_dashboard),
                    label: 'Control',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.qr_code_scanner_outlined),
                    activeIcon: Icon(Icons.qr_code_scanner),
                    label: 'Operación',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.insights_outlined),
                    activeIcon: Icon(Icons.insights),
                    label: 'Reportes',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.admin_panel_settings_outlined),
                    activeIcon: Icon(Icons.admin_panel_settings),
                    label: 'Gestión',
                  ),
                ]
              : const [
                  BottomNavigationBarItem(
                    icon: Icon(Icons.home_outlined),
                    activeIcon: Icon(Icons.home),
                    label: 'Inicio',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.list_alt_outlined),
                    activeIcon: Icon(Icons.list_alt),
                    label: 'Reservas',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.qr_code_scanner_outlined),
                    activeIcon: Icon(Icons.qr_code_scanner),
                    label: 'Escanear',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.insights_outlined),
                    activeIcon: Icon(Icons.insights),
                    label: 'Reporte',
                  ),
                ],
        ),
      ),
    );
  }
}

// AdminInicioScreen REDISEÑADO (sin cambios, ya estaba bien)
class AdminInicioScreen extends StatelessWidget {
  final VoidCallback onCerrarSesion;
  final int espaciosLibres;
  final int espaciosOcupados;
  final int reservasHoy;

  /// Reservas activas o en curso en este momento.
  final int reservasVigentes;
  final int totalEspacios;
  final bool isLoading;
  final Function(int) onNavegar;

  const AdminInicioScreen({
    super.key,
    required this.onCerrarSesion,
    required this.espaciosLibres,
    required this.espaciosOcupados,
    required this.reservasHoy,
    this.reservasVigentes = 0,
    required this.totalEspacios,
    required this.isLoading,
    required this.onNavegar,
  });

  @override
  Widget build(BuildContext context) {
    // Sin espacios creados, las barras quedan vacías (evita dividir por 0).
    double proporcion(int valor) =>
        totalEspacios == 0 ? 0 : (valor / totalEspacios).clamp(0.0, 1.0);
    final porcentajeLibres = proporcion(espaciosLibres);
    final porcentajeOcupados = proporcion(espaciosOcupados);
    final porcentajeReservas = proporcion(reservasHoy);

    return Scaffold(
      backgroundColor: context.paleta.superficieAlta,
      body: isLoading
          ? Center(
              child: CircularProgressIndicator(color: context.paleta.primario),
            )
          : CustomScrollView(
              slivers: [
                // Hero Section
                SliverToBoxAdapter(
                  child: Container(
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
                              color: context.paleta.degradadoB.withOpacity(
                                0.25,
                              ),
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
                              color: context.paleta.degradadoA.withOpacity(
                                0.12,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        // Content
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                            child: Column(
                              children: [
                                // Top bar
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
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
                                              'ADMINISTRADOR',
                                              style: TextStyle(
                                                color: context
                                                    .paleta
                                                    .primarioClaro,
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
                                          tooltip: 'Apariencia',
                                          icon: Icon(
                                            Icons.palette_outlined,
                                            color: context.paleta.texto,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              mostrarSelectorTema(context),
                                        ),
                                        GestureDetector(
                                          onTap: onCerrarSesion,
                                          child: Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: context.paleta.error
                                                  .withOpacity(0.12),
                                              border: Border.all(
                                                color: context.paleta.error
                                                    .withOpacity(0.2),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                            ),
                                            child: Icon(
                                              Icons.logout,
                                              color: context.paleta.errorTexto,
                                              size: 17,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                // Greeting
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.paleta.naranja.withOpacity(
                                      0.15,
                                    ),
                                    border: Border.all(
                                      color: context.paleta.naranja.withOpacity(
                                        0.3,
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.admin_panel_settings,
                                        color: context.paleta.naranja,
                                        size: 10,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Admin · Entrada del parqueadero',
                                        style: TextStyle(
                                          color: context.paleta.naranja,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Panel de control',
                                  style: TextStyle(
                                    color: context.paleta.texto,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Estado en tiempo real del parqueadero',
                                  style: TextStyle(
                                    color: context.paleta.textoTenue,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Stats Grid usando SliverGrid
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                  sliver: SliverGrid(
                    delegate: SliverChildListDelegate([
                      _statCard(
                        context,
                        icon: Icons.local_parking,
                        value: espaciosLibres,
                        total: totalEspacios,
                        label: 'Espacios libres',
                        color: context.paleta.primario,
                        progress: porcentajeLibres,
                      ),
                      _statCard(
                        context,
                        icon: Icons.two_wheeler,
                        value: espaciosOcupados,
                        total: totalEspacios,
                        label: 'Ocupados ahora',
                        color: context.paleta.exito,
                        progress: porcentajeOcupados,
                      ),
                      _statCard(
                        context,
                        icon: Icons.calendar_today,
                        value: reservasHoy,
                        total: null,
                        label: 'Reservas hoy',
                        color: context.paleta.aviso,
                        progress: porcentajeReservas,
                      ),
                      _statCard(
                        context,
                        icon: Icons.grid_on,
                        value: totalEspacios,
                        total: null,
                        label: 'Espacios totales',
                        color: context.paleta.morado,
                        progress: 1.0,
                      ),
                    ]),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.5,
                        ),
                  ),
                ),
                // Acceso rápido
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Acceso rápido',
                          style: TextStyle(
                            color: context.paleta.texto,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _quickAccessItem(
                          context,
                          icon: Icons.list_alt,
                          title: 'Ver reservas activas',
                          subtitle: 'Gestionar reservas en curso',
                          count: reservasVigentes,
                          iconBg: context.paleta.primario.withOpacity(0.2),
                          iconColor: context.paleta.primarioClaro,
                          onTap: () => onNavegar(1),
                        ),
                        const SizedBox(height: 8),
                        _quickAccessItem(
                          context,
                          icon: Icons.qr_code_scanner,
                          title: 'Escanear código QR',
                          subtitle: 'Registrar entrada / salida',
                          count: null,
                          iconBg: context.paleta.exito.withOpacity(0.15),
                          iconColor: context.paleta.exito,
                          onTap: () => onNavegar(2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _statCard(
    BuildContext context, {
    required IconData icon,
    required int value,
    int? total,
    required String label,
    required Color color,
    required double progress,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.paleta.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 15),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value.toString(),
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              if (total != null)
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(
                    '/$total',
                    style: TextStyle(
                      color: context.paleta.textoTenue,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: context.paleta.textoTenue, fontSize: 9),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 2,
              backgroundColor: context.paleta.texto.withOpacity(0.06),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickAccessItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    int? count,
    required Color iconBg,
    required Color iconColor,
    required VoidCallback onTap,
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
              width: 36,
              height: 36,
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
                    title,
                    style: TextStyle(
                      color: context.paleta.texto,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: context.paleta.textoTenue,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
            if (count != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: context.paleta.primario.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    color: context.paleta.primarioClaro,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            Icon(Icons.chevron_right, color: context.paleta.divisor, size: 14),
          ],
        ),
      ),
    );
  }
}
