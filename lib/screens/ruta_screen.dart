import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../config/secretos.dart';
import '../models/reserva.dart';
import '../services/llegada_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../theme/paleta.dart';

/// Cómo va el usuario respecto al plazo de su reserva.
enum _Ritmo { aTiempo, justo, noAlcanza, vencida }

/// Mapa "Ruta al parqueadero" dentro de la app (opción D): posición en vivo,
/// ruta de TomTom, siguiente indicación, tiempo restante y, si hay una
/// reserva activa, si alcanza a llegar antes de que venza.
///
/// Si el usuario pulsa "Cancelar reserva", la pantalla se cierra devolviendo
/// `true`; quien la abrió pide la confirmación y cancela.
class RutaScreen extends StatefulWidget {
  const RutaScreen({
    super.key,
    this.fechaExpiracion,
    this.codigoEspacio,
    this.reservaId,
  });

  /// Si hay una reserva activa: su límite para validar el QR (cuenta
  /// regresiva), el espacio y su id (para enterarse si se valida, vence o
  /// se cancela mientras el mapa está abierto).
  final DateTime? fechaExpiracion;
  final String? codigoEspacio;
  final String? reservaId;

  @override
  State<RutaScreen> createState() => _RutaScreenState();
}

class _RutaScreenState extends State<RutaScreen> with WidgetsBindingObserver {
  Color get _azul => context.paleta.primario;

  /// Punto de "tu ubicación": azul en ambos temas, como en los mapas.
  static const _azulUbicacion = Color(0xFF2171E5);
  Color get _verde => context.paleta.exito;
  Color get _amarillo => context.paleta.aviso;
  Color get _rojo => context.paleta.error;
  Color get _textoSuave => context.paleta.textoSecundario;

  /// Se considera "llegó" a menos de estos metros de la entrada.
  static const _radioLlegadaMapa = 60.0;

  /// Recalcular la ruta si se aleja más que esto del trazado…
  static const _desvioMaximo = 60.0;

  /// …pero no más seguido que esto. Además, estando en la ruta se vuelve a
  /// pedir cada [_refrescoTrafico] para actualizar el tiempo con el tráfico.
  /// Tope de [_maxRecalculos] por sesión (cuota gratuita de TomTom: 20.000
  /// rutas al mes).
  static const _esperaEntreRecalculos = Duration(seconds: 45);
  static const _refrescoTrafico = Duration(minutes: 2);
  static const _maxRecalculos = 30;

  /// Con menos de este margen entre la llegada estimada y el vencimiento se
  /// avisa que va justo.
  static const _margenJusto = Duration(minutes: 2);

  final _llegada = LlegadaService();
  final _reservas = ReservaService();
  final _mapa = MapController();

  EstimacionLlegada? _ruta;
  LatLng? _yo;
  double? _precision;
  bool _gpsDebil = false;
  ProblemaUbicacion? _problema;
  bool _cargando = true;
  bool _seguirme = true;
  bool _llego = false;
  DateTime _ultimoRecalculo = DateTime.fromMillisecondsSinceEpoch(0);
  int _recalculos = 0;
  bool _recalculando = false;

  /// Aviso temporal bajo la indicación ("Nueva ruta: ~8 min").
  String? _aviso;
  Timer? _avisoTimer;

  /// Estado de la reserva si dejó de estar `activa` con el mapa abierto.
  EstadoReserva? _estadoFinal;
  _Ritmo? _ritmoAnterior;

  /// El mapa ya se dibujó: antes de eso, mover la cámara lanza una excepción
  /// (y cortaba el inicio del seguimiento: el punto quedaba quieto).
  bool _mapaListo = false;

  /// Cuándo llegó la última lectura del GPS (para el respaldo y el aviso de
  /// "ubicación sin actualizar").
  DateTime? _ultimaLectura;
  bool _consultandoRespaldo = false;
  bool _seguimientoCaido = false;
  bool _enPrimerPlano = true;

  StreamSubscription<Position>? _posiciones;
  StreamSubscription<ServiceStatus>? _estadoGps;
  StreamSubscription<Reserva?>? _reserva;
  Timer? _reloj;
  Timer? _refresco;
  Timer? _reintentoSeguimiento;

  bool get _conReserva => widget.fechaExpiracion != null;

  /// Ya no hay nada que guiar (la reserva se validó, venció o se canceló).
  bool get _terminado => _estadoFinal != null || _ritmo == _Ritmo.vencida;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Pantalla encendida mientras guía (como Waze / Google Maps).
    WakelockPlus.enable();
    _iniciar();
    // Si apaga el GPS en medio del camino, se avisa.
    _estadoGps = Geolocator.getServiceStatusStream().listen((estado) {
      if (!mounted) return;
      if (estado == ServiceStatus.disabled) {
        setState(() => _problema = ProblemaUbicacion.servicioApagado);
      } else if (_problema == ProblemaUbicacion.servicioApagado) {
        _iniciar();
      }
    });
    // Cada segundo: cuenta regresiva de la reserva, aviso si deja de
    // alcanzar y respaldo si el GPS dejó de enviar lecturas.
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_conReserva) _avisarCambioDeRitmo();
      _respaldoSiNoHayLecturas();
    });
    // Tiempo actualizado con el tráfico mientras va en camino.
    _refresco = Timer.periodic(const Duration(seconds: 30), (_) {
      final yo = _yo;
      if (yo == null || _llego || _terminado) return;
      if (DateTime.now().difference(_ultimoRecalculo) >= _refrescoTrafico) {
        _recalcular(yo, porDesvio: false);
      }
    });
    final reservaId = widget.reservaId;
    if (reservaId != null && reservaId.isNotEmpty) {
      _reserva = _reservas.escucharReserva(reservaId).listen((reserva) {
        if (!mounted || reserva == null) return;
        if (reserva.estado != EstadoReserva.activa) {
          setState(() => _estadoFinal = reserva.estado);
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    _posiciones?.cancel();
    _estadoGps?.cancel();
    _reserva?.cancel();
    _reloj?.cancel();
    _refresco?.cancel();
    _avisoTimer?.cancel();
    _reintentoSeguimiento?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _enPrimerPlano = state == AppLifecycleState.resumed;
    if (!_enPrimerPlano) return;
    if (_problema != null) {
      _iniciar();
    } else if (_seguimientoCaido) {
      // Android no deja iniciar el seguimiento con la app en segundo plano:
      // si se cayó mientras tanto, se reinicia al volver.
      _seguirUbicacion();
    }
  }

  Future<void> _iniciar() async {
    setState(() {
      _cargando = true;
      _problema = null;
    });
    try {
      final ruta = await _llegada.estimar();
      if (!mounted) return;
      setState(() {
        _ruta = ruta;
        _yo = ruta.origen;
        _precision = ruta.precisionMetros;
        _llego =
            LlegadaService.distanciaLineaRecta(ruta.origen) <=
            _radioLlegadaMapa;
        _ultimoRecalculo = DateTime.now();
      });
      // El encuadre lo hace el mapa al dibujarse (onMapReady); nada antes
      // del seguimiento puede fallar.
      await _seguirUbicacion();
    } on UbicacionNoDisponibleException catch (e) {
      if (mounted) setState(() => _problema = e.problema);
    } catch (e) {
      debugPrint('[ruta] error al iniciar: $e');
      if (mounted) setState(() => _problema = ProblemaUbicacion.sinSenal);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Escucha la posición en vivo. Si el flujo falla, se reintenta en unos
  /// segundos con la app a la vista, o al volver a ella (si fue porque apagó
  /// el GPS, lo maneja [_estadoGps]).
  Future<void> _seguirUbicacion() async {
    _reintentoSeguimiento?.cancel();
    _seguimientoCaido = false;
    await _posiciones?.cancel();
    _ultimaLectura = DateTime.now();
    _posiciones = _llegada.escucharUbicacion().listen(
      _alMoverse,
      onError: (e) {
        debugPrint('[ruta] error del GPS: $e');
        _seguimientoCaido = true;
        _reintentoSeguimiento?.cancel();
        _reintentoSeguimiento = Timer(const Duration(seconds: 3), () {
          if (mounted && _problema == null && _enPrimerPlano) {
            _seguirUbicacion();
          }
        });
      },
    );
  }

  /// Si pasan 15 s sin lecturas (con lecturas cada ~2 s, eso es un
  /// problema, no una parada), se pide la ubicación directamente; si el
  /// seguimiento se cayó y la app está a la vista, se reinicia.
  Future<void> _respaldoSiNoHayLecturas() async {
    final ultima = _ultimaLectura;
    if (ultima == null ||
        _problema != null ||
        _consultandoRespaldo ||
        DateTime.now().difference(ultima) < const Duration(seconds: 15)) {
      return;
    }
    _consultandoRespaldo = true;
    try {
      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _alMoverse(posicion);
      if (mounted && _enPrimerPlano && _seguimientoCaido) {
        await _seguirUbicacion();
      }
    } catch (e) {
      debugPrint('[ruta] respaldo sin lectura: $e');
    } finally {
      _consultandoRespaldo = false;
    }
  }

  void _alMoverse(Position posicion) {
    if (!mounted) return;
    _ultimaLectura = DateTime.now();
    // Lecturas con mucho error (wifi/antenas) hacen "saltar" el punto: se
    // ignoran si ya se tiene una posición.
    if (posicion.accuracy > LlegadaService.precisionMaximaMetros &&
        _yo != null) {
      setState(() {
        _gpsDebil = true;
        _precision = posicion.accuracy;
      });
      return;
    }
    final yo = LatLng(posicion.latitude, posicion.longitude);
    setState(() {
      _yo = yo;
      _precision = posicion.accuracy;
      _gpsDebil = false;
      _llego = LlegadaService.distanciaLineaRecta(yo) <= _radioLlegadaMapa;
    });
    if (_seguirme) _moverCamara(() => _mapa.move(yo, _mapa.camera.zoom));

    // ¿Tomó otro camino? Recalcular (con moderación).
    final ruta = _ruta;
    if (_llego || _terminado || ruta == null) return;
    final fueraDeRuta =
        ruta.puntos.isNotEmpty && _distanciaARuta(yo, ruta) > _desvioMaximo;
    final puede =
        DateTime.now().difference(_ultimoRecalculo) > _esperaEntreRecalculos;
    if (fueraDeRuta && puede) _recalcular(yo, porDesvio: true);
  }

  /// Pide una ruta nueva desde [desde]: porque se desvió o para actualizar
  /// el tiempo con el tráfico.
  Future<void> _recalcular(LatLng desde, {required bool porDesvio}) async {
    if (_recalculando || _recalculos >= _maxRecalculos) return;
    _recalculando = true;
    _recalculos++;
    _ultimoRecalculo = DateTime.now();
    if (mounted) setState(() {});
    final antes = _segundosRestantes();
    try {
      final nueva = await _llegada.estimarDesde(desde);
      if (!mounted) return;
      setState(() => _ruta = nueva);
      final minutos = (nueva.tiempoSegundos / 60).ceil();
      if (porDesvio) {
        _mostrarAviso('Tomaste otro camino. Nueva ruta: ~$minutos min');
      } else if (antes != null && (nueva.tiempoSegundos - antes).abs() >= 120) {
        _mostrarAviso(
          nueva.tiempoSegundos > antes
              ? 'Más tráfico en la ruta: ahora ~$minutos min'
              : 'El tráfico mejoró: ahora ~$minutos min',
        );
      }
    } finally {
      _recalculando = false;
      if (mounted) setState(() {});
    }
  }

  void _mostrarAviso(String texto) {
    _avisoTimer?.cancel();
    setState(() => _aviso = texto);
    _avisoTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _aviso = null);
    });
  }

  // ---- Tiempo y plazo ----------------------------------------------------

  /// Segundos estimados para llegar: el tiempo de la última ruta de TomTom,
  /// en proporción a lo que falta de ella.
  int? _segundosRestantes() {
    final ruta = _ruta;
    final yo = _yo;
    if (ruta == null || yo == null) return null;
    if (_llego) return 0;
    if (ruta.distanciaMetros <= 0) return ruta.tiempoSegundos;
    final metros = _metrosRestantes(yo, ruta);
    return (ruta.tiempoSegundos * metros / ruta.distanciaMetros).round();
  }

  Duration? get _quedaReserva {
    final expira = widget.fechaExpiracion;
    if (expira == null) return null;
    return expira.difference(RelojServidor.ahora().toUtc());
  }

  _Ritmo? get _ritmo {
    final queda = _quedaReserva;
    if (queda == null) return null;
    if (queda.inSeconds <= 0) return _Ritmo.vencida;
    final eta = _segundosRestantes();
    if (eta == null || _llego) return _Ritmo.aTiempo;
    final margen = queda.inSeconds - eta;
    if (margen < 0) return _Ritmo.noAlcanza;
    if (margen < _margenJusto.inSeconds) return _Ritmo.justo;
    return _Ritmo.aTiempo;
  }

  /// Vibra al pasar a "vas justo" o "no alcanzas".
  void _avisarCambioDeRitmo() {
    final ritmo = _ritmo;
    if (ritmo == _ritmoAnterior) return;
    if (ritmo == _Ritmo.noAlcanza || ritmo == _Ritmo.vencida) {
      HapticFeedback.heavyImpact();
    } else if (ritmo == _Ritmo.justo) {
      HapticFeedback.mediumImpact();
    }
    _ritmoAnterior = ritmo;
  }

  /// Segundos sin lecturas del GPS, si son más de 20 (si no, null).
  int? get _sinActualizar {
    final ultima = _ultimaLectura;
    if (ultima == null || _llego) return null;
    final s = DateTime.now().difference(ultima).inSeconds;
    return s > 20 ? s : null;
  }

  static String _mmss(Duration d) {
    if (d.isNegative) return '0:00';
    return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  static String _minutos(int segundos) => '~${(segundos / 60).ceil()} min';

  // ---- Geometría ---------------------------------------------------------

  static double _metros(LatLng a, LatLng b) => Geolocator.distanceBetween(
    a.latitude,
    a.longitude,
    b.latitude,
    b.longitude,
  );

  /// Índice del punto de la ruta más cercano a [yo].
  static int _indiceCercano(LatLng yo, List<LatLng> puntos) {
    var mejor = 0;
    var menor = double.infinity;
    for (var i = 0; i < puntos.length; i++) {
      final d = _metros(yo, puntos[i]);
      if (d < menor) {
        menor = d;
        mejor = i;
      }
    }
    return mejor;
  }

  static double _distanciaARuta(LatLng yo, EstimacionLlegada ruta) =>
      _metros(yo, ruta.puntos[_indiceCercano(yo, ruta.puntos)]);

  /// Metros que faltan siguiendo la ruta (o en línea recta si no hay ruta).
  double _metrosRestantes(LatLng yo, EstimacionLlegada ruta) {
    if (ruta.puntos.length < 2) return LlegadaService.distanciaLineaRecta(yo);
    final i = _indiceCercano(yo, ruta.puntos);
    var total = _metros(yo, ruta.puntos[i]);
    for (var j = i; j < ruta.puntos.length - 1; j++) {
      total += _metros(ruta.puntos[j], ruta.puntos[j + 1]);
    }
    return total;
  }

  /// Mueve la cámara solo si el mapa ya está dibujado; un fallo al moverla
  /// nunca debe afectar el seguimiento.
  void _moverCamara(void Function() mover) {
    if (!_mapaListo) return;
    try {
      mover();
    } catch (e) {
      debugPrint('[ruta] no se pudo mover el mapa: $e');
    }
  }

  void _encuadrar() {
    final yo = _yo;
    if (yo == null) return;
    final puntos = [yo, LlegadaService.destino, ...?_ruta?.puntos];
    _moverCamara(
      () => _mapa.fitCamera(
        CameraFit.coordinates(
          coordinates: puntos,
          padding: const EdgeInsets.fromLTRB(40, 170, 40, 260),
          maxZoom: 17,
        ),
      ),
    );
  }

  // ---- Pantalla ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Si se muestra otra cosa en lugar del mapa, al volver se dibuja de nuevo.
    if (_problema != null || _ruta == null) _mapaListo = false;
    return Scaffold(
      backgroundColor: context.paleta.fondo,
      appBar: AppBar(
        backgroundColor: context.paleta.cabecera,
        foregroundColor: context.paleta.texto,
        title: const Text(
          'Ruta al parqueadero',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: _problema != null
          ? _bloqueoUbicacion(_problema!)
          : _cargando && _ruta == null
          ? _cargandoRuta()
          : Stack(
              children: [
                _buildMapa(),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Column(
                    children: [
                      _tarjetaSuperior(),
                      if (_aviso != null) ...[
                        const SizedBox(height: 8),
                        _chipAviso(_aviso!),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              '© TomTom · © OpenStreetMap',
                              style: TextStyle(
                                color: context.paleta.texto.withOpacity(0.54),
                                fontSize: 9,
                              ),
                            ),
                          ),
                          FloatingActionButton.small(
                            heroTag: 'recentrar',
                            backgroundColor: _seguirme
                                ? _azul
                                : context.paleta.sobrePrimario,
                            onPressed: () {
                              setState(() => _seguirme = true);
                              final yo = _yo;
                              if (yo != null) {
                                _moverCamara(() => _mapa.move(yo, 17));
                              }
                            },
                            child: Icon(
                              Icons.my_location,
                              color: _seguirme
                                  ? context.paleta.sobrePrimario
                                  : _azul,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _tarjetaResumen(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _cargandoRuta() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(color: _azul),
        const SizedBox(height: 14),
        Text(
          'Buscando tu ubicación…',
          style: TextStyle(color: _textoSuave, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _buildMapa() {
    final yo = _yo;
    final ruta = _ruta;
    final conTomTom = tomtomApiKey.isNotEmpty;
    return FlutterMap(
      mapController: _mapa,
      options: MapOptions(
        initialCenter: yo ?? LlegadaService.destino,
        initialZoom: 15,
        onMapReady: () {
          _mapaListo = true;
          // Tras el primer cuadro, cuando el mapa ya conoce su tamaño.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _encuadrar();
          });
        },
        // Si el usuario mueve el mapa, deja de seguirlo hasta "recentrar".
        onPositionChanged: (_, conGesto) {
          if (conGesto && _seguirme) setState(() => _seguirme = false);
        },
      ),
      children: [
        TileLayer(
          // Mapa de TomTom (misma clave, requiere el producto "API de
          // visualización de mapas"); si falla, OpenStreetMap.
          urlTemplate: conTomTom
              ? 'https://api.tomtom.com/map/1/tile/basic/${context.paleta.esOscura ? 'night' : 'main'}/{z}/{x}/{y}.png?key=$tomtomApiKey'
              : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          fallbackUrl: conTomTom
              ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
              : null,
          userAgentPackageName: 'com.example.parkinguts',
        ),
        if (ruta != null && ruta.puntos.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: ruta.puntos,
                strokeWidth: 6,
                color: _azul,
                borderStrokeWidth: 2,
                borderColor: Colors.white,
              ),
            ],
          ),
        // Margen de error del GPS alrededor del usuario.
        if (yo != null && (_precision ?? 0) > 15)
          CircleLayer(
            circles: [
              CircleMarker(
                point: yo,
                radius: _precision!,
                useRadiusInMeter: true,
                color: _azulUbicacion.withOpacity(0.15),
                borderColor: _azulUbicacion.withOpacity(0.4),
                borderStrokeWidth: 1,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            Marker(
              point: LlegadaService.destino,
              width: 40,
              height: 40,
              child: Container(
                decoration: BoxDecoration(
                  color: _verde,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Center(
                  child: Text(
                    'P',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            ),
            if (yo != null)
              Marker(
                point: yo,
                width: 26,
                height: 26,
                child: Container(
                  decoration: BoxDecoration(
                    color: _gpsDebil ? Colors.grey : _azulUbicacion,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 6),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _tarjeta({required Widget child, Color? borde}) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.paleta.superficie.withOpacity(0.95),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: (borde ?? _azul).withOpacity(0.5)),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10)],
    ),
    child: child,
  );

  Widget _filaIcono(IconData icono, Color color, String texto) => Row(
    children: [
      Icon(icono, color: color, size: 30),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          texto,
          style: TextStyle(
            color: context.paleta.texto,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );

  Widget _chipAviso(String texto) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: _azul,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.alt_route, color: context.paleta.sobrePrimario, size: 16),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            style: TextStyle(
              color: context.paleta.sobrePrimario,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  /// Arriba: la siguiente indicación, o "llegaste", o cómo terminó la
  /// reserva.
  Widget _tarjetaSuperior() {
    final espacio = widget.codigoEspacio;
    switch (_estadoFinal) {
      case EstadoReserva.enCurso:
        return _tarjeta(
          borde: _verde,
          child: _filaIcono(
            Icons.check_circle,
            _verde,
            espacio == null
                ? '¡Ingreso registrado! Ya puedes estacionar.'
                : '¡Ingreso registrado! Ya puedes estacionar en el $espacio.',
          ),
        );
      case EstadoReserva.cancelada:
      case EstadoReserva.canceladaAdmin:
      case EstadoReserva.expirada:
      case EstadoReserva.completada:
        return _tarjeta(
          borde: _rojo,
          child: _filaIcono(Icons.cancel, _rojo, _textoFinal(_estadoFinal!)),
        );
      case EstadoReserva.activa:
      case null:
        break;
    }
    if (_llego) {
      return _tarjeta(
        borde: _verde,
        child: _filaIcono(
          Icons.check_circle,
          _verde,
          espacio == null
              ? '¡Llegaste al parqueadero!'
              : '¡Llegaste! Muestra tu QR en la entrada para ocupar el '
                    '$espacio.',
        ),
      );
    }
    return _tarjetaIndicacion();
  }

  static String _textoFinal(EstadoReserva estado) => switch (estado) {
    EstadoReserva.cancelada => 'Cancelaste la reserva.',
    EstadoReserva.canceladaAdmin => 'Administración canceló tu reserva.',
    EstadoReserva.completada => 'Tu reserva ya terminó.',
    _ => 'Tu reserva venció.',
  };

  Widget _tarjetaIndicacion() {
    final ruta = _ruta;
    final yo = _yo;
    String texto;
    String? distancia;
    if (ruta == null || yo == null || ruta.instrucciones.isEmpty) {
      texto = ruta?.fuente == FuenteEstimacion.zonaDeLlegada
          ? 'Ya estás cerca: dirígete a la entrada del parqueadero'
          : 'Dirígete al punto verde (P)';
    } else {
      final recorrido = ruta.distanciaMetros - _metrosRestantes(yo, ruta);
      final siguiente = ruta.instrucciones.firstWhere(
        (i) => i.metrosDesdeInicio > recorrido + 10,
        orElse: () => ruta.instrucciones.last,
      );
      texto = siguiente.mensaje;
      final faltan = siguiente.metrosDesdeInicio - recorrido;
      if (faltan > 0) {
        distancia = 'En ${EstimacionLlegada.formatearDistancia(faltan)}';
      }
    }
    return _tarjeta(
      child: Row(
        children: [
          Icon(Icons.turn_right, color: context.paleta.texto, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (distancia != null)
                  Text(
                    distancia,
                    style: TextStyle(
                      color: _textoSuave,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                Text(
                  texto,
                  style: TextStyle(
                    color: context.paleta.texto,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Abajo: cuánto falta y, con reserva, si alcanza a llegar a tiempo.
  Widget _tarjetaResumen() {
    final ruta = _ruta;
    final yo = _yo;
    final eta = _segundosRestantes();
    final ritmo = _estadoFinal == null ? _ritmo : null;
    final queda = _quedaReserva;

    var restante = 'Calculando…';
    if (_llego) {
      restante = 'Estás en la entrada';
    } else if (ruta != null && yo != null && eta != null) {
      restante =
          'Faltan ${_minutos(eta)} · '
          '${EstimacionLlegada.formatearDistancia(_metrosRestantes(yo, ruta))}';
    }

    final color = switch (ritmo) {
      _Ritmo.aTiempo => _verde,
      _Ritmo.justo => _amarillo,
      _Ritmo.noAlcanza || _Ritmo.vencida => _rojo,
      null => _azul,
    };

    return _tarjeta(
      borde: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ritmo != _Ritmo.vencida && _estadoFinal == null)
            Row(
              children: [
                Icon(Icons.two_wheeler, color: _verde),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    restante,
                    style: TextStyle(
                      color: context.paleta.texto,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (_recalculando)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          if (ritmo != null && queda != null)
            ..._estadoPlazo(ritmo, queda, eta ?? 0),
          if (_terminado) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _azul,
                  foregroundColor: context.paleta.sobrePrimario,
                ),
                child: const Text('Salir del mapa'),
              ),
            ),
          ] else ...[
            if (ruta != null) ...[
              const SizedBox(height: 6),
              Text(
                'Fuente: ${ruta.fuente.descripcion}',
                style: TextStyle(color: _textoSuave, fontSize: 11),
              ),
            ],
            const SizedBox(height: 2),
            Text(
              _sinActualizar != null
                  ? 'Tu ubicación no se actualiza hace $_sinActualizar s. '
                        'Revisa que el GPS siga activo.'
                  : _gpsDebil
                  ? 'Señal de GPS débil (±${_precision?.round()} m): tu '
                        'posición puede no ser exacta.'
                  : 'Mantén la ubicación activa durante el camino'
                        '${_precision == null ? '' : ' · GPS ±${_precision!.round()} m'}.',
              style: TextStyle(
                color: _gpsDebil || _sinActualizar != null
                    ? _amarillo
                    : context.paleta.primarioClaro,
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Mensajes según cómo va respecto al vencimiento de la reserva.
  List<Widget> _estadoPlazo(_Ritmo ritmo, Duration queda, int eta) {
    Widget titulo(String texto, Color color) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        texto,
        style: TextStyle(
          color: color,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    Widget detalle(String texto) => Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(texto, style: TextStyle(color: _textoSuave, fontSize: 12)),
    );
    final vence = _mmss(queda);
    final sobran = ((queda.inSeconds - eta) / 60).floor();

    switch (ritmo) {
      case _Ritmo.aTiempo:
        return [
          titulo(
            _llego
                ? 'Muestra tu QR antes de que venza ($vence)'
                : sobran >= 1
                ? 'Vas a tiempo: te sobran ~$sobran min'
                : 'Vas a tiempo',
            _verde,
          ),
          if (!_llego) detalle('Tu reserva vence en $vence'),
        ];
      case _Ritmo.justo:
        return [
          titulo('Vas justo de tiempo', _amarillo),
          detalle(
            'Tu reserva vence en $vence. Evita desvíos y paradas para '
            'alcanzar a validar el QR.',
          ),
        ];
      case _Ritmo.noAlcanza:
        return [
          titulo('Con esta ruta no alcanzas a llegar', _rojo),
          detalle(
            'Llegas en ${_minutos(eta)} y tu reserva vence en $vence. Si no '
            'validas el QR a tiempo, la reserva vence y el espacio queda '
            'libre para otros. El tiempo no se puede ampliar.',
          ),
          if (widget.reservaId != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.close, size: 18),
                label: const Text('Cancelar reserva y liberar el espacio'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _rojo,
                  side: BorderSide(color: _rojo),
                ),
              ),
            ),
          ],
        ];
      case _Ritmo.vencida:
        return [
          titulo('Tu reserva venció', _rojo),
          detalle(
            'No alcanzaste a validar el QR. El espacio queda libre para '
            'otros; si todavía lo necesitas, haz una nueva reserva.',
          ),
        ];
    }
  }

  Widget _bloqueoUbicacion(ProblemaUbicacion problema) {
    final apagado = problema == ProblemaUbicacion.servicioApagado;
    final aAjustes =
        problema == ProblemaUbicacion.permisoBloqueado ||
        problema == ProblemaUbicacion.precisionReducida;
    final (titulo, texto) = switch (problema) {
      ProblemaUbicacion.precisionReducida => (
        'Activa la ubicación precisa',
        'Con ubicación aproximada el mapa no puede guiarte. En Ajustes → '
            'Permisos → Ubicación, activa "Usar ubicación precisa".',
      ),
      ProblemaUbicacion.sinSenal => (
        'No encontramos tu ubicación',
        'No hay señal de GPS en este momento. Intenta de nuevo, idealmente '
            'al aire libre.',
      ),
      _ => (
        'Activa tu ubicación para ver la ruta',
        'El mapa necesita tu ubicación para guiarte al parqueadero.',
      ),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_off_outlined,
              color: context.paleta.primarioClaro,
              size: 48,
            ),
            const SizedBox(height: 14),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.paleta.texto,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(color: _textoSuave, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () async {
                if (apagado) {
                  await _llegada.abrirAjustesUbicacion();
                } else if (aAjustes) {
                  await _llegada.abrirAjustesApp();
                } else {
                  await _iniciar();
                }
              },
              icon: const Icon(Icons.my_location, size: 18),
              label: Text(
                apagado
                    ? 'Activar ubicación'
                    : aAjustes
                    ? 'Abrir ajustes'
                    : problema == ProblemaUbicacion.sinSenal
                    ? 'Volver a intentar'
                    : 'Dar permiso',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _azul,
                foregroundColor: context.paleta.sobrePrimario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
