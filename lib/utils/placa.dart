import 'package:flutter/services.dart';

/// Placa de motocicleta colombiana: 3 letras, 2 números y 1 letra
/// (p. ej. JHD65W). Se acepta escrita con guion (JHD-65W) o con espacios,
/// pero se guarda siempre en mayúsculas y sin guion. Las reglas de la base de
/// datos exigen el mismo formato.
class PlacaMoto {
  PlacaMoto._();

  static final _formato = RegExp(r'^[A-Z]{3}[0-9]{2}[A-Z]$');

  static const mensajeError =
      'La placa debe tener 3 letras, 2 números y 1 letra (ej. JHD65W)';

  /// "jhd-65w" -> "JHD65W".
  static String normalizar(String texto) =>
      texto.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

  static bool esValida(String texto) => _formato.hasMatch(normalizar(texto));

  /// Mensaje de error, o `null` si es válida.
  static String? validar(String texto) {
    if (normalizar(texto).isEmpty) return 'Escribe la placa de tu moto';
    return esValida(texto) ? null : mensajeError;
  }

  /// Para el campo de texto: convierte a mayúsculas mientras se escribe y
  /// solo deja letras, números y un guion (máximo 7 caracteres: JHD-65W).
  static final List<TextInputFormatter> formateadores = [
    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
    LengthLimitingTextInputFormatter(7),
    TextInputFormatter.withFunction(
      (anterior, nuevo) => nuevo.copyWith(text: nuevo.text.toUpperCase()),
    ),
  ];
}
