// Vista previa de pantallas sin iniciar sesión (datos de ejemplo), para
// revisarlas en el emulador con ambos temas:
//   flutter run -t tool/prueba_pantallas_main.dart -d emulator-5554
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:geopark/config/documentos.dart';
import 'package:geopark/screens/admin_home_screen.dart';
import 'package:geopark/screens/centro_control_screen.dart';
import 'package:geopark/screens/reportes_screen.dart';
import 'package:geopark/screens/ayuda_soporte_screen.dart';
import 'package:geopark/screens/configuracion_screen.dart';
import 'package:geopark/screens/documento_screen.dart';
import 'package:geopark/screens/editar_perfil_screen.dart';
import 'package:geopark/screens/inicio_screen.dart';
import 'package:geopark/screens/login_screen.dart';
import 'package:geopark/screens/notificaciones_screen.dart';
import 'package:geopark/screens/olvide_contrasena_screen.dart';
import 'package:geopark/screens/operacion_screen.dart';
import 'package:geopark/screens/perfil_screen.dart';
import 'package:geopark/screens/qr_screen.dart';
import 'package:geopark/screens/register_screen.dart';
import 'package:geopark/screens/ruta_screen.dart';
import 'package:geopark/services/reloj_servidor.dart';
import 'package:geopark/theme/tema.dart';
import 'package:geopark/services/avisos_reserva.dart';
import 'package:geopark/widgets/ajuste_horario.dart';

import 'datos_ejemplo.dart';

final _datos = DatosEjemplo();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  RelojServidor.iniciar();
  await TemaApp.cargar();
  await AvisosReserva.iniciar();
  runApp(
    ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaApp.modo,
      builder: (context, modo, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: TemaApp.claro(),
        darkTheme: TemaApp.oscuro(),
        themeMode: modo,
        home: const _Menu(),
      ),
    ),
  );
}

final _notificaciones = <Map<String, dynamic>>[
  {
    'tipo': 'confirmada',
    'titulo': 'Reserva confirmada',
    'mensaje': 'Tu espacio S1-007 ha sido reservado correctamente.',
    'tiempo': 'Hace 2 min',
    'leida': false,
  },
  {
    'tipo': 'cancelada',
    'titulo': 'Reserva vencida',
    'mensaje': 'No validaste el QR a tiempo; el espacio se liberó.',
    'tiempo': 'Ayer',
    'leida': true,
  },
];

Map<String, String> _reserva() => {
  'numeroReserva': 'RES-PRUEBA',
  'espacio': 'S1-007',
  'codigo': 'S1-007',
  'sotano': '1',
  'estado': 'activa',
  'fecha': '3/10/2026',
  'horaInicio': '07:30',
  'fechaExpiracion': DateTime.now()
      .toUtc()
      .add(const Duration(minutes: 8))
      .toIso8601String(),
};

class _Menu extends StatelessWidget {
  const _Menu();

  @override
  Widget build(BuildContext context) {
    final pantallas = <String, WidgetBuilder>{
      'Ajuste de horario': (_) => Scaffold(
        appBar: AppBar(title: const Text('Ajustes')),
        body: const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: AjusteHorario(),
        ),
      ),
      'Probar aviso (en 20 s)': (ctx) {
        // Reserva simulada de 10 min que vence en 2 min 20 s.
        final ahora = DateTime.now();
        AvisosReserva.programar(
          codigoEspacio: 'S1-007',
          creada: ahora.subtract(const Duration(minutes: 7, seconds: 40)),
          vence: ahora.add(const Duration(minutes: 2, seconds: 20)),
        );
        return const Scaffold(
          body: Center(child: Text('Aviso programado para dentro de 20 s')),
        );
      },
      'Login': (_) => const AuthScreen(),
      'Registro': (_) => const RegisterScreen(),
      'Olvidé mi contraseña': (_) => const OlvideContrasenaScreen(),
      'Inicio': (_) => InicioScreen(
        onNavegar: (_) {},
        notificaciones: _notificaciones,
        sinLeer: 1,
        onMarcarLeidas: () {},
        nombre: 'Jhon Blanco',
        cuposDisponibles: 143,
        totalCupos: 198,
        reservasActivas: 1,
        historialReservas: [_reserva()],
      ),
      'QR': (_) => Scaffold(
        body: QRScreen(
          reservas: [_reserva()],
          onCancelarReserva: () {},
          onReservaFinalizada: (_) {},
        ),
      ),
      'Ruta al parqueadero': (_) => RutaScreen(
        fechaExpiracion: DateTime.now().toUtc().add(const Duration(minutes: 6)),
        codigoEspacio: 'S1-007',
      ),
      'Perfil': (_) => PerfilScreen(
        nombre: 'Jhon Emerson Blanco Pineda',
        correo: 'jemersonblanco@uts.edu.co',
        placa: 'GHT12G',
        notificaciones: _notificaciones,
        onCerrarSesion: () {},
        onActualizar: (a, b, c) {},
      ),
      'Editar perfil': (_) => EditarPerfilScreen(
        nombre: 'Jhon Emerson Blanco Pineda',
        correo: 'jemersonblanco@uts.edu.co',
        placa: 'GHT12G',
        onGuardar: (a, b, c) {},
      ),
      'Configuración': (_) => const ConfiguracionScreen(),
      'Ayuda y soporte': (_) => const AyudaSoporteScreen(),
      'Guía de uso': (_) => DocumentoScreen(documento: Documentos.guia(10)),
      'Notificaciones': (_) =>
          NotificacionesScreen(notificaciones: _notificaciones),
      'Admin: inicio': (_) => Scaffold(
        body: AdminInicioScreen(
          onCerrarSesion: () {},
          espaciosLibres: 143,
          espaciosOcupados: 41,
          reservasHoy: 27,
          totalEspacios: 198,
          isLoading: false,
          onNavegar: (_) {},
        ),
      ),
      'Super: centro de control': (_) => CentroControlScreen(
        onIrA: (_) {},
        onCerrarSesion: () {},
        fuentes: FuentesCentroControl(
          espacios: Stream.value(_datos.espacios),
          reservas: Stream.value(_datos.reservas),
          usuarios: Stream.value(_datos.usuarios),
          suspensiones: Stream.value(_datos.suspensiones),
          historial: Stream.value(_datos.historial),
        ),
      ),
      'Super: operación': (_) => const OperacionScreen(),
      'Super: reportes': (_) => ReportesScreen(
        completo: true,
        cargarReservas: () async => _datos.reservas,
        cargarUsuarios: () async => _datos.usuarios,
      ),
      'Admin: reporte del día': (_) => ReportesScreen(
        completo: false,
        cargarReservas: () async => _datos.reservas,
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vista previa'),
        actions: [
          IconButton(
            tooltip: 'Cambiar tema',
            icon: const Icon(Icons.contrast),
            onPressed: () => TemaApp.cambiar(
              Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark,
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          for (final e in pantallas.entries)
            ListTile(
              dense: true,
              title: Text(e.key),
              onTap: () =>
                  Navigator.push(context, MaterialPageRoute(builder: e.value)),
            ),
        ],
      ),
    );
  }
}
