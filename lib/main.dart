import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/auth_service.dart';
import 'services/reloj_servidor.dart';
import 'services/usuario_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/admin_home_screen.dart';
import 'theme/paleta.dart';
import 'theme/tema.dart';
import 'services/avisos_reserva.dart'; // ← Importar el verdadero AdminHomePage

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Cierra la sesión desde cualquier pantalla. Primero vuelve a la ruta raíz
/// (la que escucha la sesión, abajo en [MyApp]) para no dejar pantallas
/// abiertas encima; al cerrarse la sesión, esa ruta muestra el login.
Future<void> cerrarSesion() async {
  navigatorKey.currentState?.popUntil((ruta) => ruta.isFirst);
  try {
    await AuthService().cerrarSesion();
  } catch (e) {
    debugPrint('Error al cerrar sesión: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  RelojServidor.iniciar();
  await TemaApp.cargar();
  await AvisosReserva.iniciar();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  /// Se crea una sola vez: si se pedía de nuevo en cada reconstrucción (p. ej.
  /// al cambiar el tema), el `StreamBuilder` se volvía a suscribir, mostraba
  /// la carga y la pantalla de inicio se destruía y volvía a crear.
  static final Stream<User?> _sesion = AuthService().cambiosDeSesion();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaApp.modo,
      builder: (context, modo, _) => _app(modo),
    );
  }

  Widget _app(ThemeMode modo) {
    return MaterialApp(
      title: 'GeoPark',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: TemaApp.claro(),
      darkTheme: TemaApp.oscuro(),
      themeMode: modo,
      // Íconos de la barra de estado acordes al tema.
      builder: (context, child) => AnnotatedRegion(
        value: TemaApp.estiloBarraEstado(context.paleta),
        child: child!,
      ),
      home: StreamBuilder<User?>(
        stream: _sesion,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.active) {
            final user = snapshot.data;
            if (user == null) {
              return const AuthScreen();
            }

            // ✅ Verificar si es admin desde Firebase
            return _PanelSegunRol(key: ValueKey(user.uid), user: user);
          }
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        },
      ),
    );
  }
}

/// Decide el panel según el rol. La consulta se guarda: antes se repetía en
/// cada reconstrucción (p. ej. al cambiar el tema), y mientras tanto la
/// pantalla de inicio se destruía y volvía a cargar desde cero.
class _PanelSegunRol extends StatefulWidget {
  const _PanelSegunRol({super.key, required this.user});

  final User user;

  @override
  State<_PanelSegunRol> createState() => _PanelSegunRolState();
}

class _PanelSegunRolState extends State<_PanelSegunRol> {
  late final Future<bool> _esAdmin = UsuarioService().tieneAccesoAdmin(
    widget.user.uid,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _esAdmin,
      builder: (context, adminSnapshot) {
        if (adminSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (adminSnapshot.data ?? false) {
          return const AdminHomePage(onCerrarSesion: cerrarSesion);
        }
        return MyHomePage(
          userId: widget.user.uid,
          email: widget.user.email ?? '',
          onCerrarSesion: cerrarSesion,
        );
      },
    );
  }
}
