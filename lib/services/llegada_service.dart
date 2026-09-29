import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:geolocator/geolocator.dart';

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
}

class UbicacionNoDisponibleException implements Exception {
  const UbicacionNoDisponibleException(this.problema);

  final ProblemaUbicacion problema;
}

/// Tiempo y distancia estimados desde la ubicación del usuario hasta la
/// entrada del parqueadero.
class EstimacionLlegada {
  const EstimacionLlegada({
    required this.distanciaMetros,
    required this.tiempoSegundos,
    required this.conTrafico,
    required this.calculadaEn,
  });

  /// Distancia por calles (TomTom) o en línea recta (respaldo).
  final int distanciaMetros;
  final int tiempoSegundos;

  /// `true` si viene de TomTom (considera el tráfico); `false` si es el
  /// respaldo distancia ÷ velocidad promedio.
  final bool conTrafico;
  final DateTime calculadaEn;

  /// Minutos redondeados hacia arriba (lo que se muestra y se compara).
  int get minutos => (tiempoSegundos / 60).ceil();

  /// "850 m" o "3,2 km".
  String get distanciaTexto => distanciaMetros < 1000
      ? '$distanciaMetros m'
      : '${(distanciaMetros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  /// Llega dentro del plazo de la reserva.
  bool llegaEn(Duration plazo) => tiempoSegundos <= plazo.inSeconds;
}

/// Calcula cuánto tardaría el usuario en llegar al parqueadero, para decidir
/// si puede reservar (requisito de llegada, ver CLAUDE.md).
///
/// La ubicación viene del GPS del celular (`geolocator`, sin costo). El
/// tiempo, de la API de enrutamiento de TomTom en modo moto y con tráfico;
/// si no hay clave o TomTom no responde, se estima con la distancia en línea
/// recta a [velocidadRespaldoKmH].
class LlegadaService {
  /// Entrada del parqueadero de sótanos de la UTS.
  static const destinoLatitud = 7.105830;
  static const destinoLongitud = -73.123216;

  static const velocidadRespaldoKmH = 25;

  /// Obtiene la ubicación actual. Lanza [UbicacionNoDisponibleException] si
  /// el GPS está apagado, no hay permiso o no hay señal.
  Future<Position> obtenerUbicacion() async {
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
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } on TimeoutException {
      final ultima = await Geolocator.getLastKnownPosition();
      if (ultima != null) return ultima;
      throw const UbicacionNoDisponibleException(ProblemaUbicacion.sinSenal);
    }
  }

  /// Ubicación + tiempo estimado de llegada.
  Future<EstimacionLlegada> estimar() async {
    final posicion = await obtenerUbicacion();
    try {
      return await _consultarTomTom(posicion);
    } catch (_) {
      return _estimarSinTrafico(posicion);
    }
  }

  Future<EstimacionLlegada> _consultarTomTom(Position origen) async {
    if (tomtomApiKey.isEmpty) throw StateError('Sin clave de TomTom');

    // El modo moto está en beta en TomTom: si no responde, se intenta como
    // carro antes de caer al respaldo sin tráfico.
    for (final modo in ['motorcycle', 'car']) {
      final uri = Uri.https(
        'api.tomtom.com',
        '/routing/1/calculateRoute/'
            '${origen.latitude},${origen.longitude}:'
            '$destinoLatitud,$destinoLongitud/json',
        {
          'key': tomtomApiKey,
          'travelMode': modo,
          'traffic': 'true',
          'routeType': 'fastest',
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
        final resumen = (jsonDecode(cuerpo)['routes'] as List).first['summary'];
        return EstimacionLlegada(
          distanciaMetros: (resumen['lengthInMeters'] as num).toInt(),
          // Según TomTom, incluye la demora por tráfico.
          tiempoSegundos: (resumen['travelTimeInSeconds'] as num).toInt(),
          conTrafico: true,
          calculadaEn: DateTime.now(),
        );
      } finally {
        cliente.close();
      }
    }
    throw StateError('TomTom no devolvió una ruta');
  }

  EstimacionLlegada _estimarSinTrafico(Position origen) {
    final metros = Geolocator.distanceBetween(
      origen.latitude,
      origen.longitude,
      destinoLatitud,
      destinoLongitud,
    );
    final metrosPorSegundo = velocidadRespaldoKmH * 1000 / 3600;
    return EstimacionLlegada(
      distanciaMetros: metros.round(),
      tiempoSegundos: (metros / metrosPorSegundo).round(),
      conTrafico: false,
      calculadaEn: DateTime.now(),
    );
  }

  /// Abre los ajustes de ubicación del celular (GPS apagado).
  Future<bool> abrirAjustesUbicacion() => Geolocator.openLocationSettings();

  /// Abre los ajustes de la app (permiso negado "para siempre").
  Future<bool> abrirAjustesApp() => Geolocator.openAppSettings();
}
