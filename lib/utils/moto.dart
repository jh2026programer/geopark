import 'package:flutter/services.dart';

/// Marca y color de la motocicleta (la placa está en `placa.dart`).
class DatosMoto {
  DatosMoto._();

  static final _marca = RegExp(r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ0-9 .\-]{2,30}$");
  static final _color = RegExp(r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ ]{3,30}$");

  /// Quita espacios sobrantes y pone la primera letra en mayúscula.
  static String normalizar(String texto) {
    final limpio = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.isEmpty) return '';
    return limpio[0].toUpperCase() + limpio.substring(1);
  }

  /// Mensaje de error, o `null` si es válida.
  static String? validarMarca(String texto) {
    final marca = normalizar(texto);
    if (marca.isEmpty) return 'Escribe la marca de tu moto';
    return _marca.hasMatch(marca) ? null : 'Marca inválida';
  }

  /// Mensaje de error, o `null` si es válido.
  static String? validarColor(String texto) {
    final color = normalizar(texto);
    if (color.isEmpty) return 'Escribe el color de tu moto';
    return _color.hasMatch(color) ? null : 'Color inválido';
  }

  /// Para mostrar "Yamaha · Negro" (vacío si no hay datos).
  static String texto(String marca, String color) =>
      [marca, color].where((dato) => dato.isNotEmpty).join(' · ');

  static final List<TextInputFormatter> formateadores = [
    LengthLimitingTextInputFormatter(30),
  ];
}
