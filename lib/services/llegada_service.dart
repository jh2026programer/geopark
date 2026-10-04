import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../config/secretos.dart';

/// Por qué no se pudo obtener la ubicación.
enum ProblemaUbicacion {
  /// El GPS / ubicación del celular está apagado.
  servicioApagado,

  /// El usuario no dio permiso (se le puede volver a pedir).
  permisoDenegado,

  /// El usuario negó el permiso "para siempre": hay que ir a los ajustes.
  permisoBloqueado,

  /// No se obtuvo una posición a tiempo (p. ej. sin señal).
  sinSenal,

  /// Dio permiso solo de "ubicación aproximada" (puede errar por cientos de
  /// metros o kilómetros): hay que activar "Usar ubicación precisa".
  precisionReducida,
}

class UbicacionNoDisponibleException implements Exception {
  const UbicacionNoDisponibleException(this.problema);

  final ProblemaUbicacion problema;
}

/// De dónde salió el tiempo estimado (se muestra al usuario).
enum FuenteEstimacion {
  /// TomTom: ruta por calles, en moto, considerando el tráfico.
  tomtom('TomTom · ruta por calles con tráfico'),

  /// Respaldo si TomTom no responde: línea recta ÷ 25 km/h.
  respaldo('Estimado sin tráfico (línea recta ÷ 25 km/h)'),

  /// A menos de [LlegadaService.radioLlegadaMetros] de la entrada y TomTom
  /// no respondió: se considera que ya llegó.
  zonaDeLlegada('Ya estás en la zona del parqueadero');

  const FuenteEstimacion(this.descripcion);

  final String descripcion;
}

/// Una indicación de la ruta ("Gire a la derecha en Carrera 24").
class InstruccionRuta {
  const InstruccionRuta({
    required this.mensaje,
    required this.metrosDesdeInicio,
    required this.punto,
  });

  final String mensaje;

  /// Distancia desde el inicio de la ruta hasta esta maniobra.
  final int metrosDesdeInicio;
  final LatLng punto;
}

/// Tiempo y distancia estimados desde la ubicación del usuario hasta la
/// entrada del parqueadero y, si vino de TomTom, la ruta para el mapa.
class EstimacionLlegada {
  const EstimacionLlegada({
    required this.origen,
    required this.distanciaMetros,
    required this.distanciaLineaRectaMetros,
    required this.tiempoSegundos,
    required this.fuente,
    required this.calculadaEn,
    this.precisionMetros,
    this.puntos = const [],
    this.instrucciones = const [],
  });

  final LatLng origen;

  /// Por calles (TomTom) o en línea recta (respaldo / zona de llegada).
  final int distanciaMetros;
  final int distanciaLineaRectaMetros;
  final int tiempoSegundos;
  final FuenteEstimacion fuente;
  final DateTime calculadaEn;

  /// Margen de error de la ubicación del GPS (null si no se conoce).
  final double? precisionMetros;

  /// Geometría de la ruta (vacía si no vino de TomTom).
  final List<LatLng> puntos;
  final List<InstruccionRuta> instrucciones;

  /// Considera el tráfico (vino de TomTom).
  bool get conTrafico => fuente == FuenteEstimacion.tomtom;

  /// Minutos redondeados hacia arriba (lo que se muestra y se compara).
  int get minutos => (tiempoSegundos / 60).ceil();

  String get distanciaTexto => formatearDistancia(distanciaMetros);

  /// Está a [LlegadaService.radioLlegadaMetros] o menos (en línea recta) de
  /// la entrada.
  bool get enZonaDeLlegada =>
      distanciaLineaRectaMetros <= LlegadaService.radioLlegadaMetros;

  /// Llega dentro del plazo de la reserva. En la zona de llegada siempre
  /// puede reservar: la ruta por calles (que se muestra igual) puede dar una
  /// vuelta de varios minutos por los sentidos de las vías.
  bool llegaEn(Duration plazo) =>
      enZonaDeLlegada || tiempoSegundos <= plazo.inSeconds;

  EstimacionLlegada conPrecision(double? metros) => EstimacionLlegada(
    origen: origen,
    distanciaMetros: distanciaMetros,
    distanciaLineaRectaMetros: distanciaLineaRectaMetros,
    tiempoSegundos: tiempoSegundos,
    fuente: fuente,
    calculadaEn: calculadaEn,
    precisionMetros: metros,
    puntos: puntos,
    instrucciones: instrucciones,
  );

  static String formatearDistancia(num metros) => metros < 1000
      ? '${metros.round()} m'
      : '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}

/// Calcula cuánto tardaría el usuario en llegar al parqueadero (requisito de
/// llegada para reservar) y la ruta para el mapa "Cómo llegar".
///
/// La ubicación viene del GPS del celular (`geolocator`, sin costo). El
/// tiempo y la ruta, de la API de enrutamiento de TomTom (moto, con tráfico,
/// instrucciones en español). Si no hay clave o TomTom no responde, se estima
/// con la distancia en línea recta a [velocidadRespaldoKmH].
class LlegadaService {
  /// Entrada del parqueadero de sótanos de la UTS.
  static const destino = LatLng(7.105830, -73.123216);

  static const velocidadRespaldoKmH = 25;

  /// Dentro de este radio (en línea recta) el usuario ya está en la zona del
  /// parqueadero: siempre puede reservar, aunque la ruta por calles de TomTom
  /// dé una vuelta más larga (la ruta se muestra igual, para guiarlo).
  static const radioLlegadaMetros = 300;

  /// Una lectura del GPS con este margen de error o menos se da por buena.
  static const precisionAceptableMetros = 30.0;

  /// Las lecturas con más error que esto se descartan al seguir la ruta.
  static const precisionMaximaMetros = 60.0;

  /// Obtiene la ubicación actual. Lanza [UbicacionNoDisponibleException] si
  /// el GPS está apagado, no hay permiso o no hay señal.
  ///
  /// La primera lectura del celular suele venir de wifi/antenas (cientos de
  /// metros de error): se escuchan lecturas hasta 12 s y se queda la más
  /// precisa (termina antes si alguna tiene ≤ [precisionAceptableMetros]).
  Future<Position> obtenerUbicacion() async {
    await verificarUbicacionDisponible();
    Position? mejor;
    final lista = Completer<void>();
    final lecturas =
        Geolocator.getPositionStream(
          locationSettings: _ajustes(distanceFilter: 0),
        ).listen(
          (p) {
            if (mejor == null || p.accuracy < mejor!.accuracy) mejor = p;
            if (p.accuracy <= precisionAceptableMetros && !lista.isCompleted) {
              lista.complete();
            }
          },
          onError: (_) {
            if (!lista.isCompleted) lista.complete();
          },
        );
    await lista.future.timeout(const Duration(seconds: 12), onTimeout: () {});
    await lecturas.cancel();
    if (mejor != null) return mejor!;

    // Sin lectura nueva: solo sirve la última conocida si es reciente.
    final ultima = await Geolocator.getLastKnownPosition();
    if (ultima != null &&
        DateTime.now().difference(ultima.timestamp) <
            const Duration(minutes: 2)) {
      return ultima;
    }
    throw const UbicacionNoDisponibleException(ProblemaUbicacion.sinSenal);
  }

  /// Lanza [UbicacionNoDisponibleException] si el GPS está apagado o no hay
  /// permiso (pide el permiso si todavía no se había pedido).
  Future<void> verificarUbicacionDisponible() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const UbicacionNoDisponibleException(
        ProblemaUbicacion.servicioApagado,
      );
    }
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.deniedForever) {
      throw const UbicacionNoDisponibleException(
        ProblemaUbicacion.permisoBloqueado,
      );
    }
    if (permiso == LocationPermission.denied) {
      throw const UbicacionNoDisponibleException(
        ProblemaUbicacion.permisoDenegado,
      );
    }
    if (await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced) {
      throw const UbicacionNoDisponibleException(
        ProblemaUbicacion.precisionReducida,
      );
    }
  }

  /// Posición en vivo para seguir la ruta en el mapa: una lectura cada ~2 s,
  /// también si está detenido (sin filtro de distancia; así "no llegan
  /// lecturas" siempre significa un problema, no una parada).
  ///
  /// Corre como servicio en primer plano (con una notificación mientras el
  /// mapa está abierto), así sigue recibiendo la ubicación con la pantalla
  /// apagada o el celular en el bolsillo. Android solo deja iniciarlo con la
  /// app en primer plano.
  Stream<Position> escucharUbicacion() => Geolocator.getPositionStream(
    locationSettings: _ajustes(distanceFilter: 0, enSegundoPlano: true),
  );

  static LocationSettings _ajustes({
    required int distanceFilter,
    bool enSegundoPlano = false,
  }) {
    if (!Platform.isAndroid) {
      return LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: distanceFilter,
      );
    }
    return AndroidSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: distanceFilter,
      intervalDuration: const Duration(seconds: 2),
      foregroundNotificationConfig: enSegundoPlano
          ? const ForegroundNotificationConfig(
              notificationTitle: 'GeoPark · Ruta al parqueadero',
              notificationText:
                  'Siguiendo tu ubicación hasta la entrada del parqueadero.',
              notificationChannelName: 'Ruta al parqueadero',
              notificationIcon: AndroidResource(
                name: 'ic_notificacion',
                defType: 'drawable',
              ),
              enableWakeLock: true,
              setOngoing: true,
            )
          : null,
    );
  }

  /// Ubicación actual + tiempo estimado de llegada (y ruta, si hay TomTom).
  Future<EstimacionLlegada> estimar() async {
    final posicion = await obtenerUbicacion();
    final estimacion = await estimarDesde(
      LatLng(posicion.latitude, posicion.longitude),
    );
    return estimacion.conPrecision(posicion.accuracy);
  }

  /// Tiempo estimado (y ruta) desde [origen]. La ruta se pide a TomTom
  /// aunque esté cerca, para poder guiarlo por las calles.
  Future<EstimacionLlegada> estimarDesde(LatLng origen) async {
    final lineaRecta = distanciaLineaRecta(origen);
    try {
      return await _consultarTomTom(origen, lineaRecta);
    } catch (_) {
      if (lineaRecta <= radioLlegadaMetros) {
        return EstimacionLlegada(
          origen: origen,
          distanciaMetros: lineaRecta.round(),
          distanciaLineaRectaMetros: lineaRecta.round(),
          tiempoSegundos: 60,
          fuente: FuenteEstimacion.zonaDeLlegada,
          calculadaEn: DateTime.now(),
        );
      }
      const metrosPorSegundo = velocidadRespaldoKmH * 1000 / 3600;
      return EstimacionLlegada(
        origen: origen,
        distanciaMetros: lineaRecta.round(),
        distanciaLineaRectaMetros: lineaRecta.round(),
        tiempoSegundos: (lineaRecta / metrosPorSegundo).round(),
        fuente: FuenteEstimacion.respaldo,
        calculadaEn: DateTime.now(),
      );
    }
  }

  static double distanciaLineaRecta(LatLng origen) =>
      Geolocator.distanceBetween(
        origen.latitude,
        origen.longitude,
        destino.latitude,
        destino.longitude,
      );

  Future<EstimacionLlegada> _consultarTomTom(
    LatLng origen,
    double lineaRecta,
  ) async {
    if (tomtomApiKey.isEmpty) throw StateError('Sin clave de TomTom');

    // El modo moto está en beta en TomTom: si no responde, se intenta como
    // carro antes de caer al respaldo sin tráfico.
    for (final modo in ['motorcycle', 'car']) {
      final uri = Uri.https(
        'api.tomtom.com',
        '/routing/1/calculateRoute/'
            '${origen.latitude},${origen.longitude}:'
            '${destino.latitude},${destino.longitude}/json',
        {
          'key': tomtomApiKey,
          'travelMode': modo,
          'traffic': 'true',
          'routeType': 'fastest',
          'instructionsType': 'text',
          'language': 'es-ES',
        },
      );
      final cliente = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      try {
        final respuesta = await (await cliente.getUrl(
          uri,
        )).close().timeout(const Duration(seconds: 10));
        final cuerpo = await respuesta.transform(utf8.decoder).join();
        if (respuesta.statusCode != 200) continue;

        final ruta = (jsonDecode(cuerpo)['routes'] as List).first as Map;
        final resumen = ruta['summary'] as Map;
        final puntos = <LatLng>[
          for (final tramo in ruta['legs'] as List)
            for (final p in (tramo as Map)['points'] as List)
              LatLng(
                ((p as Map)['latitude'] as num).toDouble(),
                (p['longitude'] as num).toDouble(),
              ),
        ];
        final guia = ruta['guidance'];
        final instrucciones = <InstruccionRuta>[
          if (guia is Map)
            for (final i in guia['instructions'] as List)
              if ((i as Map)['message'] != null && i['point'] is Map)
                InstruccionRuta(
                  mensaje: i['message'].toString(),
                  metrosDesdeInicio:
                      (i['routeOffsetInMeters'] as num?)?.toInt() ?? 0,
                  punto: LatLng(
                    ((i['point'] as Map)['latitude'] as num).toDouble(),
                    (i['point']['longitude'] as num).toDouble(),
                  ),
                ),
        ];
        return EstimacionLlegada(
          origen: origen,
          distanciaMetros: (resumen['lengthInMeters'] as num).toInt(),
          distanciaLineaRectaMetros: lineaRecta.round(),
          // Según TomTom, incluye la demora por tráfico.
          tiempoSegundos: (resumen['travelTimeInSeconds'] as num).toInt(),
          fuente: FuenteEstimacion.tomtom,
          calculadaEn: DateTime.now(),
          puntos: puntos,
          instrucciones: instrucciones,
        );
      } finally {
        cliente.close();
      }
    }
    throw StateError('TomTom no devolvió una ruta');
  }

  /// Abre los ajustes de ubicación del celular (GPS apagado).
  Future<bool> abrirAjustesUbicacion() => Geolocator.openLocationSettings();

  /// Abre los ajustes de la app (permiso negado "para siempre").
  Future<bool> abrirAjustesApp() => Geolocator.openAppSettings();
}
