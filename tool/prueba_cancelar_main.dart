// Prueba de la app completa contra los emuladores locales de Firebase (no
// toca los datos reales). Sirve para probar cancelar, entrar y salir sin
// usar cuentas reales.
//
//   1. firebase emulators:start --only auth,database
//   2. node tool/sembrar_emuladores.mjs   (crea la cuenta y una reserva activa)
//   3. flutter run -t tool/prueba_cancelar_main.dart -d emulator-5554
//
// El APK de depuración necesita permitir HTTP sin cifrar hacia 10.0.2.2
// (la dirección del computador vista desde el emulador de Android).
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:geopark/main.dart';
import 'package:geopark/services/avisos_reserva.dart';
import 'package:geopark/services/reloj_servidor.dart';
import 'package:geopark/theme/tema.dart';

import 'sembrar_emuladores.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseDatabase.instance.useDatabaseEmulator('10.0.2.2', 9000);
  await FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: CuentaPrueba.correo,
    password: CuentaPrueba.clave,
  );
  RelojServidor.iniciar();
  await TemaApp.cargar();
  await AvisosReserva.iniciar();
  runApp(const MyApp());
}
