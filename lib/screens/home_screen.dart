import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/avisos_reserva.dart';
import '../models/espacio.dart';
import '../models/reserva.dart';
import '../services/auth_service.dart';
import '../services/configuracion_service.dart';
import '../services/espacio_service.dart';
import '../services/reserva_service.dart';
import '../services/usuario_service.dart';
import 'reservar_screen.dart';
import 'qr_screen.dart';
import 'perfil_screen.dart';
import 'reservas_screen.dart';
import 'inicio_screen.dart';
import '../theme/paleta.dart';

class MyHomePage extends StatefulWidget {
  final String userId;
  final String email;
  final VoidCallback onCerrarSesion;

  const MyHomePage({
    super.key,
    required this.userId,
    required this.email,
    required this.onCerrarSesion,
  });

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  List<Map<String, String>> reservas = [];
  bool _isLoading = true;
  String _nombre = '';

  /// Primer nombre + primer apellido, para el saludo de Inicio.
  String _nombreCorto = '';
  String _placa = '';

  // Variables para cupos
  int _espaciosLibres = 0;
  // Capacidad = cantidad de nodos en `espacios/`.
  int _totalEspacios = 0;

  // Los cupos se escuchan en vivo: antes se leían una sola vez (al abrir la
  // app, al volver a ella o tras las acciones propias) y no cambiaban cuando
  // otro celular reservaba.
  StreamSubscription<List<Espacio>>? _espaciosSubscription;
  List<Espacio> _espacios = [];
  Timer? _timerVencidas;
  bool _expirando = false;

  // ✅ NOTIFICACIONES - Inicializar como lista DINÁMICA
  List<Map<String, dynamic>> notificaciones = [];
  int sinLeer = 0;

  final _authService = AuthService();
  final _usuarioService = UsuarioService();
  final _espacioService = EspacioService();
  final _reservaService = ReservaService();

  // Escucha la reserva vigente mientras exista, sin importar la pestaña
  // abierta, para enterarse de la entrada/salida/expiración/cancelación.
  StreamSubscription<Reserva?>? _reservaSubscription;
  // Mientras el usuario cancela desde aquí, el listener ignora la
  // `cancelada` resultante (ya la maneja `_cancelarReserva`).
  bool _cancelandoReserva = false;

  // Escucha `reservasVigentes/{uid}`: si la misma cuenta reserva desde otro
  // dispositivo, esta pantalla también la muestra.
  StreamSubscription<String?>? _punteroSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConfiguracionService.iniciar();
    _cargarDatosUsuario();
    _cargarReservaActiva();
    _escucharEspacios();
    _cargarNotificaciones();
    _escucharPunteroVigente();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reservaSubscription?.cancel();
    _punteroSubscription?.cancel();
    _espaciosSubscription?.cancel();
    _timerVencidas?.cancel();
    super.dispose();
  }

  /// Al volver a la app (p. ej. tras tener la pantalla apagada) se recargan
  /// los cupos, lo que además expira las reservas vencidas.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _cargarCupos();
      // P. ej. al volver de permitir "Alarmas y recordatorios".
      _sincronizarAviso();
    }
  }

  void _escucharPunteroVigente() {
    if (widget.userId.isEmpty) return;
    _punteroSubscription = _reservaService
        .escucharReservaVigenteDe(widget.userId)
        .listen((reservaId) async {
          if (!mounted || reservaId == null) return;
          final actual = reservas.isEmpty
              ? null
              : reservas.last['numeroReserva'];
          if (actual == reservaId) return;
          try {
            final reserva = await _reservaService.obtenerReserva(reservaId);
            if (!mounted || reserva == null || !reserva.estaVigente) return;
            setState(() => reservas = [_reservaAMapa(reserva)]);
            _escucharReservaVigente();
          } catch (e) {
            // P. ej. el puntero se escribe un instante antes que la reserva
            // al reservar desde este mismo dispositivo.
            print("Reserva vigente aún no disponible: $e");
          }
        });
  }

  /// Aviso en el celular antes de que venza la reserva: se programa
  /// mientras está `activa` y se quita en cualquier otro caso.
  void _sincronizarAviso() {
    final r = reservas.isEmpty ? null : reservas.last;
    final vence = DateTime.tryParse(r?['fechaExpiracion'] ?? '');
    if (r != null &&
        r['estado'] == EstadoReserva.activa.valor &&
        vence != null) {
      AvisosReserva.programar(
        codigoEspacio: r['codigo'] ?? r['espacio'] ?? '',
        vence: vence,
      );
    } else {
      AvisosReserva.cancelar();
    }
  }

  /// Una sola vez: si Android no permite alarmas exactas, el aviso de
  /// vencimiento puede llegar tarde; se ofrece activarlas.
  Future<void> _ofrecerAvisosExactos() async {
    const clave = 'ofrecioAvisosExactos';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(clave) == true) return;
      // Espera a que se resuelva el permiso de notificaciones.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!await AvisosReserva.permitidas() ||
          await AvisosReserva.exactosPermitidos()) {
        return;
      }
      await prefs.setBool(clave, true);
      if (!mounted) return;
      final permitir = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Avisos a tiempo'),
          content: const Text(
            'Para que el aviso "tu reserva está por vencer" llegue justo a '
            'tiempo, permite "Alarmas y recordatorios" para GeoPark. Sin '
            'esto, Android puede retrasarlo unos minutos.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ahora no'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Permitir'),
            ),
          ],
        ),
      );
      if (permitir == true) {
        await AvisosReserva.pedirExactos();
        // Reprograma el aviso de esta reserva ya con alarma exacta.
        _sincronizarAviso();
      }
    } catch (e) {
      debugPrint('No se pudo ofrecer avisos exactos: $e');
    }
  }

  /// (Re)inicia el listener sobre la reserva vigente, o lo detiene si no hay.
  void _escucharReservaVigente() {
    _sincronizarAviso();
    _reservaSubscription?.cancel();
    _reservaSubscription = null;
    if (reservas.isEmpty) return;

    final reservaId = reservas.last['numeroReserva'];
    if (reservaId == null) return;

    _reservaSubscription = _reservaService.escucharReserva(reservaId).listen((
      reserva,
    ) {
      if (reserva == null || !mounted) return;
      // Ignora eventos de una reserva que ya no es la vigente.
      if (reservas.isEmpty || reservas.last['numeroReserva'] != reserva.id) {
        return;
      }

      if (reserva.estaVigente) {
        if (reservas.last['estado'] != reserva.estado.valor) {
          setState(() {
            reservas[reservas.length - 1] = {
              ...reservas.last,
              'estado': reserva.estado.valor,
            };
          });
          // Ya entró (en curso): el aviso de vencimiento sobra.
          _sincronizarAviso();
        }
      } else if (!(reserva.estado == EstadoReserva.cancelada &&
          _cancelandoReserva)) {
        _onReservaFinalizada(reserva.estado);
      }
    });
  }

  /// Hay una reserva `activa` o `en_curso`: no se puede reservar otra.
  bool get _hayReservaVigente => reservas.any(
    (r) =>
        r['estado'] == EstadoReserva.activa.valor ||
        r['estado'] == EstadoReserva.enCurso.valor,
  );

  // ✅ Cargar notificaciones desde Firebase (convertir a lista dinámica)
  Future<void> _cargarNotificaciones() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    try {
      final tempList = await _usuarioService.obtenerNotificaciones(userId);

      setState(() {
        notificaciones = tempList; // ✅ Asignar lista dinámica
        sinLeer = notificaciones.where((n) => n['leida'] == false).length;
      });
    } catch (e) {
      print("Error cargando notificaciones: $e");
      setState(() {
        notificaciones = [];
        sinLeer = 0;
      });
    }
  }

  // ✅ Guardar notificaciones en Firebase
  Future<void> _guardarNotificaciones() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    try {
      await _usuarioService.guardarNotificaciones(userId, notificaciones);
    } catch (e) {
      print("Error guardando notificaciones: $e");
    }
  }

  // ✅ AGREGAR NOTIFICACIÓN
  void _agregarNotificacion(
    String titulo,
    String mensaje, {
    String tipo = 'confirmada',
  }) {
    final nuevaNoti = {
      'tipo': tipo,
      'titulo': titulo,
      'mensaje': mensaje,
      'tiempo': _getTiempoRelativo(),
      'leida': false,
    };

    setState(() {
      notificaciones.insert(0, nuevaNoti);
      sinLeer++;
    });

    _guardarNotificaciones();
  }

  String _getTiempoRelativo() {
    return 'Ahora mismo';
  }

  void _escucharEspacios() {
    _espaciosSubscription = _espacioService.escucharEspacios().listen((
      espacios,
    ) {
      if (!mounted) return;
      _espacios = espacios;
      // Los espacios fuera de servicio no cuentan en la capacidad.
      final enServicio = espacios.where((e) => !e.fueraDeServicio);
      setState(() {
        _espaciosLibres = enServicio
            .where((e) => e.estado == EstadoEspacio.disponible)
            .length;
        _totalEspacios = enServicio.length;
      });
      _cargarCupos();
    }, onError: (e) => debugPrint('Error escuchando los cupos: $e'));
    // Mientras la app está abierta, cada minuto se liberan las reservas
    // vencidas (de cualquier usuario) que encuentre; el listener refleja el
    // cambio.
    _timerVencidas = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _cargarCupos(),
    );
  }

  /// Expiración perezosa sobre los últimos espacios recibidos (sin volver a
  /// descargarlos). Los cupos se actualizan solos por el listener.
  Future<void> _cargarCupos() async {
    if (_expirando || _espacios.isEmpty) return;
    _expirando = true;
    try {
      await _reservaService.expirarVencidas(_espacios);
    } catch (e) {
      debugPrint('Error revisando reservas vencidas: $e');
    } finally {
      _expirando = false;
    }
  }

  Future<void> _cargarDatosUsuario() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) return;

    try {
      final usuario = await _usuarioService.obtenerUsuario(userId);
      if (usuario != null) {
        setState(() {
          _nombre = usuario.nombre.isNotEmpty
              ? usuario.nombre
              : widget.email.split('@').first;
          _nombreCorto = usuario.nombreCorto.isNotEmpty
              ? usuario.nombreCorto
              : widget.email.split('@').first;
          _placa = usuario.placa;
        });
      } else {
        setState(() {
          _nombre = widget.email.split('@').first;
          _nombreCorto = _nombre;
          _placa = '';
        });
      }
    } catch (e) {
      print("Error cargando datos: $e");
      setState(() {
        _nombre = widget.email.split('@').first;
        _nombreCorto = _nombre;
        _placa = '';
      });
    }
  }

  Future<void> _cargarReservaActiva() async {
    final userId = _authService.usuarioActual?.uid;
    if (userId == null) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final reservasUsuario = await _reservaService.obtenerReservasDeUsuario(
        userId,
      );

      if (mounted) {
        List<Map<String, String>> tempReservas = [];

        for (final reserva in reservasUsuario) {
          if (reserva.estaVigente) {
            tempReservas.add(_reservaAMapa(reserva));
            break;
          }
        }

        setState(() {
          reservas = tempReservas;
        });
        _escucharReservaVigente();
      }
    } catch (e) {
      print("Error cargando reserva: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Forma de mapa que usan hoy las pantallas hijas (QR, Inicio, Reservar).
  Map<String, String> _reservaAMapa(Reserva reserva) {
    return {
      'espacio': reserva.espacioId,
      'codigo': reserva.codigoEspacio,
      'sotano': reserva.sotano.toString(),
      'fecha': reserva.fecha,
      'horaInicio': reserva.horaInicio,
      'numeroReserva': reserva.id,
      'estado': reserva.estado.valor,
      'fechaExpiracion': reserva.fechaExpiracion.toIso8601String(),
    };
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  void _agregarReserva(Map<String, String> reserva) {
    setState(() {
      reservas.clear();
      reservas.add(reserva);
    });
    _escucharReservaVigente();
    _ofrecerAvisosExactos();

    // ✅ NOTIFICACIÓN: Reserva confirmada
    _agregarNotificacion(
      '✅ Reserva confirmada',
      'Tu espacio ${reserva['codigo'] ?? reserva['espacio']} ha sido reservado correctamente.',
    );

    _cargarCupos();
    setState(() => _selectedIndex = 3);
  }

  void _actualizarPerfil(
    String nuevoNombre,
    String nuevoNombreCorto,
    String nuevaPlaca,
  ) {
    setState(() {
      _nombre = nuevoNombre;
      _nombreCorto = nuevoNombreCorto;
      _placa = nuevaPlaca;
    });
  }

  /// Cancela la reserva vigente. La pantalla se actualiza al instante:
  /// Firebase aplica el cambio en el celular de inmediato y lo envía al
  /// servidor. Antes se esperaba la respuesta del servidor y, con mala señal,
  /// el QR se quedaba quieto hasta cambiar de pestaña. Si el servidor la
  /// rechaza, la reserva vuelve a aparecer y se avisa.
  Future<void> _cancelarReserva() async {
    if (reservas.isEmpty || _cancelandoReserva) return;

    final reserva = reservas.last;
    final espacio = reserva['espacio'];
    final codigo = reserva['codigo'] ?? espacio;
    final numeroReserva = reserva['numeroReserva'];
    if (espacio == null || numeroReserva == null) return;

    _cancelandoReserva = true;
    final envio = _reservaService.cancelarReserva(
      reservaId: numeroReserva,
      espacioId: espacio,
      usuarioId: widget.userId,
    );

    setState(() => reservas.clear());
    _escucharReservaVigente();
    final mensajero = ScaffoldMessenger.of(context);
    mensajero.showSnackBar(
      const SnackBar(
        content: Text('✅ Reserva cancelada'),
        backgroundColor: Colors.green,
      ),
    );
    // Si el servidor tarda (sin señal), se avisa que falta enviarla.
    final aviso = Timer(const Duration(seconds: 6), () {
      if (!mounted) return;
      mensajero.showSnackBar(
        const SnackBar(
          content: Text(
            'Sin conexión estable: la cancelación se enviará apenas haya '
            'señal. No cierres la app.',
          ),
          duration: Duration(seconds: 6),
        ),
      );
    });

    try {
      await envio;
      aviso.cancel();
      _agregarNotificacion(
        '❌ Reserva cancelada',
        'Has cancelado tu reserva del espacio $codigo.',
        tipo: 'cancelada',
      );
      _cargarCupos();
    } catch (e) {
      aviso.cancel();
      debugPrint('No se pudo cancelar la reserva: $e');
      await _volverAMostrar(numeroReserva);
      mensajero.showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo cancelar la reserva. Revisa tu conexión e inténtalo '
            'de nuevo.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      _cancelandoReserva = false;
    }
  }

  /// Si la cancelación falló, vuelve a mostrar la reserva (si sigue vigente).
  Future<void> _volverAMostrar(String reservaId) async {
    try {
      final reserva = await _reservaService.obtenerReserva(reservaId);
      if (!mounted || reserva == null || !reserva.estaVigente) return;
      if (reservas.isNotEmpty) return;
      setState(() => reservas = [_reservaAMapa(reserva)]);
      _escucharReservaVigente();
    } catch (e) {
      debugPrint('No se pudo volver a leer la reserva: $e');
    }
  }

  /// La reserva terminó en Firebase (la finalizó el admin, expiró o la
  /// canceló alguien más). Solo actualiza el estado local: no escribe en la
  /// reserva. Puede llamarse varias veces para la misma reserva (listener de
  /// esta pantalla, listener y temporizador de `QRScreen`), por eso sale si
  /// ya no hay reserva.
  void _onReservaFinalizada(EstadoReserva estadoFinal) {
    if (reservas.isEmpty) return;

    final espacio = reservas.last['codigo'] ?? reservas.last['espacio'];
    setState(() => reservas.clear());
    _escucharReservaVigente();
    _cargarCupos();

    switch (estadoFinal) {
      case EstadoReserva.completada:
        _agregarNotificacion(
          '🏁 Reserva finalizada',
          'Registraste la salida del espacio $espacio.',
        );
      case EstadoReserva.expirada:
        _agregarNotificacion(
          '⏰ Reserva expirada',
          'Tu reserva del espacio $espacio expiró porque no se validó el ingreso a tiempo.',
          tipo: 'expirada',
        );
      case EstadoReserva.cancelada:
        _agregarNotificacion(
          '❌ Reserva cancelada',
          'Tu reserva del espacio $espacio fue cancelada.',
          tipo: 'cancelada',
        );
      case EstadoReserva.canceladaAdmin:
        _agregarNotificacion(
          '❌ Reserva cancelada por administración',
          'Un administrador canceló tu reserva del espacio $espacio.',
          tipo: 'cancelada',
        );
      case EstadoReserva.activa:
      case EstadoReserva.enCurso:
        break;
    }
  }

  void _marcarLeidas() {
    setState(() {
      for (var i = 0; i < notificaciones.length; i++) {
        notificaciones[i]['leida'] = true;
      }
      sinLeer = 0;
    });
    _guardarNotificaciones();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: context.paleta.fondo,
        body: Center(
          child: CircularProgressIndicator(color: context.paleta.primario),
        ),
      );
    }

    final reservasActivas = reservas
        .where((r) => r['estado'] == 'activa' || r['estado'] == 'en_curso')
        .length;

    final List<Widget> pages = [
      InicioScreen(
        onNavegar: _onItemTapped,
        notificaciones: notificaciones,
        sinLeer: sinLeer,
        onMarcarLeidas: _marcarLeidas,
        nombre: _nombreCorto,
        cuposDisponibles: _espaciosLibres,
        totalCupos: _totalEspacios,
        reservasActivas: reservasActivas,
        historialReservas: reservas.toList(),
      ),
      const ReservasScreen(),
      ReservarScreen(
        onReservaConfirmada: _agregarReserva,
        onNavegar: _onItemTapped,
        hayReservaActiva: _hayReservaVigente,
        userId: widget.userId,
      ),
      QRScreen(
        reservas: reservas,
        onCancelarReserva: _cancelarReserva,
        onReservaFinalizada: _onReservaFinalizada,
      ),
      PerfilScreen(
        nombre: _nombre,
        correo: widget.email,
        placa: _placa,
        notificaciones: notificaciones, // ✅ PASAR NOTIFICACIONES
        onCerrarSesion: widget.onCerrarSesion,
        onActualizar: _actualizarPerfil,
      ),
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
        body: pages[_selectedIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          type: BottomNavigationBarType.fixed,
          backgroundColor: context.paleta.superficie,
          selectedItemColor: context.paleta.primario,
          unselectedItemColor: context.paleta.esOscura
              ? context.paleta.primarioClaro
              : context.paleta.textoTenue,
          elevation: 0,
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
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined),
              activeIcon: Icon(Icons.history),
              label: 'Reservas',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.local_parking_outlined),
              activeIcon: Icon(Icons.local_parking),
              label: 'Reservar',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.qr_code_outlined),
              activeIcon: Icon(Icons.qr_code),
              label: 'QR',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }
}
