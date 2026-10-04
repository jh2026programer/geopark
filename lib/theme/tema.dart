import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'paleta.dart';

/// Tema elegido por el usuario (Configuración → Apariencia). Se guarda en el
/// celular; por defecto sigue al del sistema.
class TemaApp {
  TemaApp._();

  static const _clave = 'tema';

  static final modo = ValueNotifier<ThemeMode>(ThemeMode.system);

  /// Lee la elección guardada (antes de `runApp`, para no parpadear).
  static Future<void> cargar() async {
    try {
      final guardado = (await SharedPreferences.getInstance()).getString(
        _clave,
      );
      modo.value = ThemeMode.values.firstWhere(
        (m) => m.name == guardado,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      modo.value = ThemeMode.system;
    }
  }

  static Future<void> cambiar(ThemeMode nuevo) async {
    modo.value = nuevo;
    try {
      await (await SharedPreferences.getInstance()).setString(
        _clave,
        nuevo.name,
      );
    } catch (_) {
      // Si no se puede guardar, el cambio igual aplica en esta sesión.
    }
  }

  static ThemeData claro() => _construir(Paleta.clara, Brightness.light);
  static ThemeData oscuro() => _construir(Paleta.oscura, Brightness.dark);

  static ThemeData _construir(Paleta p, Brightness brillo) {
    final esquema = ColorScheme.fromSeed(
      seedColor: p.primario,
      brightness: brillo,
      primary: p.primario,
      onPrimary: p.sobrePrimario,
      surface: p.superficie,
      onSurface: p.texto,
      error: p.error,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brillo,
      colorScheme: esquema,
      scaffoldBackgroundColor: p.fondo,
      extensions: [p],
      dialogTheme: DialogThemeData(
        backgroundColor: p.superficie,
        titleTextStyle: TextStyle(
          color: p.texto,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: TextStyle(color: p.textoSecundario, fontSize: 14),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.superficie),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primario),
      // Botones con el color principal y texto legible encima, aunque la
      // pantalla no indique colores.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primario,
          foregroundColor: p.sobrePrimario,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.primarioClaro),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primario,
        foregroundColor: p.sobrePrimario,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primario,
        selectionHandleColor: p.primario,
        selectionColor: p.primario.withOpacity(0.3),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.cabecera,
        foregroundColor: p.textoCabecera,
        systemOverlayStyle: estiloBarraEstado(p),
      ),
      snackBarTheme: const SnackBarThemeData(
        contentTextStyle: TextStyle(color: Colors.white),
      ),
    );
  }

  /// Íconos de la barra de estado (hora, batería) legibles sobre la
  /// cabecera de cada tema.
  static SystemUiOverlayStyle estiloBarraEstado(Paleta p) => p.esOscura
      ? SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: p.fondo,
          systemNavigationBarIconBrightness: Brightness.light,
        )
      : SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: p.fondo,
          systemNavigationBarIconBrightness: Brightness.dark,
        );
}
