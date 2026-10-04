import 'package:flutter/material.dart';

/// Logo de GeoPark: pin de ubicación con una moto, sobre verde UTS.
///
/// - [conFondo]: cuadro redondeado verde (ícono de la app, login, paneles).
/// - Sin fondo: solo el pin (p. ej. sobre la cabecera de color).
///
/// El mismo dibujo genera el ícono del celular
/// (`flutter test tool/generar_icono_test.dart`).
class LogoGeoPark extends StatelessWidget {
  const LogoGeoPark({
    super.key,
    this.tamano = 64,
    this.conFondo = true,
    this.radio,
  });

  final double tamano;
  final bool conFondo;

  /// Radio de las esquinas del fondo (por defecto, 26 % del tamaño).
  final double? radio;

  static const verdeClaro = Color(0xFF8CC63F);
  static const verde = Color(0xFF3A7D10);

  @override
  Widget build(BuildContext context) {
    final pin = _Pin(tamano: tamano * (conFondo ? 0.78 : 1));
    if (!conFondo) return SizedBox.square(dimension: tamano, child: pin);
    return Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radio ?? tamano * 0.26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [verdeClaro, verde],
        ),
      ),
      child: pin,
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.tamano});

  final double tamano;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: tamano,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.location_on, size: tamano, color: Colors.white),
          // La cabeza del pin está en el 40 % superior del ícono.
          Positioned(
            top: tamano * 0.19,
            child: Container(
              width: tamano * 0.44,
              height: tamano * 0.44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.two_wheeler,
                size: tamano * 0.34,
                color: LogoGeoPark.verde,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
