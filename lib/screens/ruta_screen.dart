import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../config/secretos.dart';
import '../services/llegada_service.dart';
import '../services/reloj_servidor.dart';

/// Mapa "Ruta al parqueadero" dentro de la app (opción D): posición en vivo,
/// ruta de TomTom, siguiente indicación y tiempo restante.
class RutaScreen extends StatefulWidget {
  const RutaScreen({super.key, this.fechaExpiracion, this.codigoEspacio});

  /// Si hay una reserva activa: su límite para validar el QR (cuenta
  /// regresiva) y el espacio.
  final DateTime? fechaExpiracion;
  final String? codigoEspacio;

  @override
  State<RutaScreen> createState() => _RutaScreenState();
}

class _RutaScreenState extends State<RutaScreen> with WidgetsBindingObserver {
  static const _azul = Color(0xFF2171E5);
  static const _verde = Color(0xFF22C55E);
  static const _textoSuave = Color(0xFF9AB8D4);

  /// Se considera "llegó" a menos de estos metros de la entrada.
  static const _radioLlegadaMapa = 60.0;

  /// Recalcular la ruta si se aleja más que esto del trazado…
  static const _desvioMaximo = 60.0;

  /// …pero no más seguido que esto, ni más de [_maxRecalculos] veces (cuota
  /// gratuita de TomTom: 20.000 rutas al mes).
  static const _esperaEntreRecalculos = Duration(seconds: 45);
  static const _maxRecalculos = 20;

  final _llegada = LlegadaService();
  final _mapa = MapController();

  EstimacionLlegada? _ruta;
  LatLng? _yo;
  ProblemaUbicacion? _problema;
  bool _cargando = true;
  bool _seguirme = true;
  bool _llego = false;
  DateTime _ultimoRecalculo = DateTime.fromMillisecondsSinceEpoch(0);
  int _recalculos = 0;
  bool _recalculando = false;

  StreamSubscription<Position>? _posiciones;
  StreamSubscription<ServiceStatus>? _estadoGps;
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    // Cuenta regresiva de la reserva.
    if (widget.fechaExpiracion != null) {
      _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _posiciones?.cancel();
    _estadoGps?.cancel();
    _reloj?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _problema != null) _iniciar();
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
        _ultimoRecalculo = DateTime.now();
      });
      _encuadrar();
      await _posiciones?.cancel();
      _posiciones = _llegada.escucharUbicacion().listen(
        _alMoverse,
        onError: (_) {
          if (mounted) {
            setState(() => _problema = ProblemaUbicacion.servicioApagado);
          }
        },
      );
    } on UbicacionNoDisponibleException catch (e) {
      if (mounted) setState(() => _problema = e.problema);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _alMoverse(Position posicion) {
    if (!mounted) return;
    final yo = LatLng(posicion.latitude, posicion.longitude);
    setState(() {
      _yo = yo;
      _llego = LlegadaService.distanciaLineaRecta(yo) <= _radioLlegadaMapa;
    });
    if (_seguirme) _mapa.move(yo, _mapa.camera.zoom);

    // ¿Se salió de la ruta? Recalcular (con moderación).
    final ruta = _ruta;
    if (_llego || ruta == null || _recalculando) return;
    final fueraDeRuta =
        ruta.puntos.isNotEmpty && _distanciaARuta(yo, ruta) > _desvioMaximo;
    final puede =
        DateTime.now().difference(_ultimoRecalculo) > _esperaEntreRecalculos &&
        _recalculos < _maxRecalculos;
    if (fueraDeRuta && puede) _recalcular(yo);
  }

  Future<void> _recalcular(LatLng desde) async {
    _recalculando = true;
    _recalculos++;
    _ultimoRecalculo = DateTime.now();
    try {
      final nueva = await _llegada.estimarDesde(desde);
      if (mounted) setState(() => _ruta = nueva);
    } finally {
      _recalculando = false;
    }
  }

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

  void _encuadrar() {
    final yo = _yo;
    if (yo == null) return;
    final puntos = [yo, LlegadaService.destino, ...?_ruta?.puntos];
    _mapa.fitCamera(
      CameraFit.coordinates(
        coordinates: puntos,
        padding: const EdgeInsets.fromLTRB(40, 170, 40, 230),
        maxZoom: 17,
      ),
    );
  }

  // ---- Pantalla ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1B3E),
        foregroundColor: Colors.white,
        title: const Text(
          'Ruta al parqueadero',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: _problema != null
          ? _bloqueoUbicacion(_problema!)
          : _cargando && _ruta == null
          ? const Center(child: CircularProgressIndicator(color: _azul))
          : Stack(
              children: [
                _buildMapa(),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: _llego ? _tarjetaLlegada() : _tarjetaIndicacion(),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: _tarjetaResumen(),
                ),
                Positioned(
                  right: 16,
                  bottom: 150,
                  child: FloatingActionButton.small(
                    heroTag: 'recentrar',
                    backgroundColor: _seguirme ? _azul : Colors.white,
                    onPressed: () {
                      setState(() => _seguirme = true);
                      final yo = _yo;
                      if (yo != null) _mapa.move(yo, 17);
                    },
                    child: Icon(
                      Icons.my_location,
                      color: _seguirme ? Colors.white : _azul,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildMapa() {
    final yo = _yo;
    final ruta = _ruta;
    final conTomTom = tomtomApiKey.isNotEmpty;
    return FlutterMap(
      mapController: _mapa,
      options: MapOptions(
        initialCenter: yo ?? LlegadaService.destino,
        initialZoom: 15,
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
              ? 'https://api.tomtom.com/map/1/tile/basic/night/{z}/{x}/{y}.png?key=$tomtomApiKey'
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
                child: const Center(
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
                    color: _azul,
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
        const Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 6, bottom: 132),
            child: Text(
              '© TomTom · © OpenStreetMap',
              style: TextStyle(color: Colors.white54, fontSize: 9),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tarjeta({required Widget child, Color? borde}) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xF21A1A2A),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: (borde ?? _azul).withOpacity(0.4)),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10)],
    ),
    child: child,
  );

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
          const Icon(Icons.turn_right, color: Colors.white, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (distancia != null)
                  Text(
                    distancia,
                    style: const TextStyle(
                      color: _textoSuave,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                Text(
                  texto,
                  style: const TextStyle(
                    color: Colors.white,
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

  Widget _tarjetaLlegada() => _tarjeta(
    borde: _verde,
    child: Row(
      children: [
        const Icon(Icons.check_circle, color: _verde, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.codigoEspacio == null
                ? '¡Llegaste al parqueadero!'
                : '¡Llegaste! Muestra tu QR en la entrada para ocupar el '
                      '${widget.codigoEspacio}.',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _tarjetaResumen() {
    final ruta = _ruta;
    final yo = _yo;
    var restante = '';
    if (ruta != null && yo != null) {
      final metros = _metrosRestantes(yo, ruta);
      // Tiempo restante proporcional a lo que falta de la ruta.
      final segundos = ruta.distanciaMetros > 0
          ? ruta.tiempoSegundos * (metros / ruta.distanciaMetros)
          : 0;
      restante =
          '~${(segundos / 60).ceil()} min · '
          '${EstimacionLlegada.formatearDistancia(metros)}';
    }

    String? cuenta;
    final expira = widget.fechaExpiracion;
    if (expira != null) {
      final queda = expira.difference(RelojServidor.ahora().toUtc());
      cuenta = queda.isNegative
          ? 'Tu reserva venció'
          : 'Tu reserva vence en ${queda.inMinutes}:${(queda.inSeconds % 60).toString().padLeft(2, '0')}';
    }

    return _tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.two_wheeler, color: _verde),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  restante.isEmpty ? 'Calculando…' : 'Faltan $restante',
                  style: const TextStyle(
                    color: Colors.white,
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
          if (cuenta != null) ...[
            const SizedBox(height: 4),
            Text(
              cuenta,
              style: const TextStyle(
                color: Color(0xFFFBBF24),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (ruta != null) ...[
            const SizedBox(height: 4),
            Text(
              'Fuente: ${ruta.fuente.descripcion}',
              style: const TextStyle(color: _textoSuave, fontSize: 11),
            ),
          ],
          const SizedBox(height: 2),
          const Text(
            'Mantén la ubicación activa durante el camino.',
            style: TextStyle(color: Color(0xFF5B9BD5), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _bloqueoUbicacion(ProblemaUbicacion problema) {
    final bloqueado = problema == ProblemaUbicacion.permisoBloqueado;
    final apagado = problema == ProblemaUbicacion.servicioApagado;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_off_outlined,
              color: Color(0xFF5B9BD5),
              size: 48,
            ),
            const SizedBox(height: 14),
            const Text(
              'Activa tu ubicación para ver la ruta',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'El mapa necesita tu ubicación para guiarte al parqueadero.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textoSuave, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () async {
                if (apagado) {
                  await _llegada.abrirAjustesUbicacion();
                } else if (bloqueado) {
                  await _llegada.abrirAjustesApp();
                } else {
                  await _iniciar();
                }
              },
              icon: const Icon(Icons.my_location, size: 18),
              label: Text(
                apagado
                    ? 'Activar ubicación'
                    : bloqueado
                    ? 'Abrir ajustes'
                    : 'Dar permiso',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _azul,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
