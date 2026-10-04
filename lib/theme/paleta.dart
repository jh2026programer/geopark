import 'package:flutter/material.dart';

/// Colores de la app según su función. Hay dos versiones:
///
/// - [Paleta.oscura]: el diseño original de GeoPark (azul sobre negro).
/// - [Paleta.clara]: colores de la UTS, verde claro y blanco, con texto verde
///   muy oscuro; el rojo solo aparece en errores.
///
/// Las pantallas no usan colores fijos: piden `context.paleta.<función>`, así
/// cambiar un color o el tema completo se hace aquí.
@immutable
class Paleta extends ThemeExtension<Paleta> {
  const Paleta({
    required this.esOscura,
    required this.fondo,
    required this.fondoDegradado,
    required this.superficie,
    required this.superficieAlta,
    required this.barraNavegacion,
    required this.cabecera,
    required this.textoCabecera,
    required this.destacada,
    required this.divisor,
    required this.texto,
    required this.textoClaro,
    required this.textoSecundario,
    required this.textoAtenuado,
    required this.textoTenue,
    required this.deshabilitado,
    required this.primario,
    required this.primarioClaro,
    required this.sobrePrimario,
    required this.degradadoA,
    required this.degradadoB,
    required this.exito,
    required this.exitoTexto,
    required this.aviso,
    required this.avisoTexto,
    required this.error,
    required this.errorTexto,
    required this.errorClaro,
    required this.errorFondo,
    required this.naranja,
    required this.morado,
    required this.gris,
  });

  final bool esOscura;

  /// Fondo de las pantallas.
  final Color fondo;

  /// Inicio del degradado de fondo del login y el registro.
  final Color fondoDegradado;

  /// Tarjetas, diálogos y listas.
  final Color superficie;

  /// Campos de texto y elementos dentro de una tarjeta.
  final Color superficieAlta;
  final Color barraNavegacion;

  /// Franja superior de las pantallas.
  final Color cabecera;

  /// Título sobre la [cabecera].
  final Color textoCabecera;

  /// Tarjeta resaltada (resúmenes, avisos informativos).
  final Color destacada;

  /// Líneas divisorias y flechas de los menús.
  final Color divisor;

  /// Texto principal.
  final Color texto;

  /// Texto secundario con más presencia (párrafos sobre tarjetas).
  final Color textoClaro;

  /// Texto secundario (descripciones).
  final Color textoSecundario;

  /// Subtítulos y botón "Volver".
  final Color textoAtenuado;

  /// Etiquetas pequeñas ("CORREO INSTITUCIONAL").
  final Color textoTenue;

  /// Texto e íconos inactivos, pistas de los campos.
  final Color deshabilitado;

  /// Botones principales, íconos y acentos.
  final Color primario;

  /// Enlaces y texto de acento.
  final Color primarioClaro;

  /// Texto e íconos sobre [primario] y sobre colores sólidos.
  final Color sobrePrimario;

  /// Degradado del avatar y decoraciones.
  final Color degradadoA;
  final Color degradadoB;

  final Color exito;
  final Color exitoTexto;
  final Color aviso;
  final Color avisoTexto;
  final Color error;
  final Color errorTexto;
  final Color errorClaro;
  final Color errorFondo;
  final Color naranja;
  final Color morado;
  final Color gris;

  /// Borde suave de tarjetas (el texto con poca opacidad).
  Color get borde => texto.withOpacity(esOscura ? 0.06 : 0.09);

  /// Diseño original de GeoPark.
  static const oscura = Paleta(
    esOscura: true,
    fondo: Color(0xFF0A0A0F),
    fondoDegradado: Color(0xFF060D1E),
    superficie: Color(0xFF1A1A2A),
    superficieAlta: Color(0xFF13131F),
    barraNavegacion: Color(0xFF0F0F17),
    cabecera: Color(0xFF0D1B3E),
    textoCabecera: Color(0xFFFFFFFF),
    destacada: Color(0xFF132952),
    divisor: Color(0xFF2A2A3D),
    texto: Color(0xFFFFFFFF),
    textoClaro: Color(0xFFC8DFF5),
    textoSecundario: Color(0xFF9AB8D4),
    textoAtenuado: Color(0xFF4A7FA5),
    textoTenue: Color(0xFF3D6E9E),
    deshabilitado: Color(0xFF2A3A50),
    primario: Color(0xFF2171E5),
    primarioClaro: Color(0xFF5B9BD5),
    sobrePrimario: Color(0xFFFFFFFF),
    degradadoA: Color(0xFF1A5CB0),
    degradadoB: Color(0xFF0D2D6E),
    exito: Color(0xFF22C55E),
    exitoTexto: Color(0xFF86EFAC),
    aviso: Color(0xFFF59E0B),
    avisoTexto: Color(0xFFFCD34D),
    error: Color(0xFFEF4444),
    errorTexto: Color(0xFFF87171),
    errorClaro: Color(0xFFFCA5A5),
    errorFondo: Color(0xFF3B1219),
    naranja: Color(0xFFFB923C),
    morado: Color(0xFFA78BFA),
    gris: Color(0xFF6B7280),
  );

  /// Colores de la UTS: verde claro y blanco.
  static const clara = Paleta(
    esOscura: false,
    fondo: Color(0xFFF4F7EF),
    fondoDegradado: Color(0xFFDDF0C4),
    superficie: Color(0xFFFFFFFF),
    superficieAlta: Color(0xFFF0F4EA),
    barraNavegacion: Color(0xFFFFFFFF),
    cabecera: Color(0xFFA9D46F),
    textoCabecera: Color(0xFF17240F),
    destacada: Color(0xFFE6F3D3),
    divisor: Color(0xFFD9E2CF),
    texto: Color(0xFF17240F),
    textoClaro: Color(0xFF2C3D22),
    textoSecundario: Color(0xFF3F5233),
    textoAtenuado: Color(0xFF2F4A1A),
    textoTenue: Color(0xFF5E7350),
    deshabilitado: Color(0xFF9AA890),
    primario: Color(0xFF3A7D10),
    primarioClaro: Color(0xFF3A7D10),
    sobrePrimario: Color(0xFFFFFFFF),
    degradadoA: Color(0xFF8CC63F),
    degradadoB: Color(0xFF3A7D10),
    exito: Color(0xFF2E7D32),
    exitoTexto: Color(0xFF2E7D32),
    aviso: Color(0xFFD97706),
    avisoTexto: Color(0xFF92400E),
    error: Color(0xFFD32F2F),
    errorTexto: Color(0xFFC62828),
    errorClaro: Color(0xFFB71C1C),
    errorFondo: Color(0xFFFDECEC),
    naranja: Color(0xFFC2410C),
    morado: Color(0xFF6D28D9),
    gris: Color(0xFF6B7280),
  );

  @override
  Paleta copyWith() => this;

  @override
  Paleta lerp(Paleta? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension PaletaContexto on BuildContext {
  /// Colores del tema actual.
  Paleta get paleta => Theme.of(this).extension<Paleta>() ?? Paleta.oscura;
}
