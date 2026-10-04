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
        stream: AuthService().cambiosDeSesion(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.active) {
            final user = snapshot.data;
            if (user == null) {
              return const AuthScreen();
            }

            // ✅ Verificar si es admin desde Firebase
            return FutureBuilder<bool>(
              future: UsuarioService().tieneAccesoAdmin(user.uid),
              builder: (context, adminSnapshot) {
                if (adminSnapshot.connectionState == ConnectionState.waiting) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }

                final esAdmin = adminSnapshot.data ?? false;

                if (esAdmin) {
                  return const AdminHomePage(onCerrarSesion: cerrarSesion);
                } else {
                  return MyHomePage(
                    userId: user.uid,
                    email: user.email ?? '',
                    onCerrarSesion: cerrarSesion,
                  );
                }
              },
            );
          }
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        },
      ),
    );
  }
}
