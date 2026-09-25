import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/usuario.dart';
import 'usuario_service.dart';

/// Creación de cuentas del personal (`admin` / `super_admin`) por parte de un
/// `super_admin`. Los usuarios normales se registran solos.
class CuentasService {
  CuentasService({UsuarioService? usuarioService})
    : _usuarioService = usuarioService ?? UsuarioService();

  final UsuarioService _usuarioService;

  /// Nombre de la segunda instancia de Firebase usada solo para crear
  /// cuentas. `createUserWithEmailAndPassword` inicia sesión con la cuenta
  /// nueva; hacerlo en una instancia aparte evita cerrar la sesión del
  /// `super_admin` (funciona en el plan gratuito, sin Admin SDK).
  static const _nombreAppSecundaria = 'geopark-crear-cuentas';

  Future<FirebaseApp> _appSecundaria() async {
    for (final app in Firebase.apps) {
      if (app.name == _nombreAppSecundaria) return app;
    }
    return Firebase.initializeApp(
      name: _nombreAppSecundaria,
      options: Firebase.app().options,
    );
  }

  /// Crea la cuenta en Firebase Auth y su nodo en `usuarios/` con [rol].
  /// Devuelve el UID. Lanza `FirebaseAuthException` (p. ej.
  /// `email-already-in-use`, `weak-password`) si Auth la rechaza.
  ///
  /// Si la cuenta se crea pero falla guardar su perfil, se borra la cuenta
  /// para no dejarla a medias.
  Future<String> crearCuentaPersonal({
    required String nombre,
    required String email,
    required String contrasenaTemporal,
    required RolUsuario rol,
  }) async {
    final auth = FirebaseAuth.instanceFor(app: await _appSecundaria());
    final credencial = await auth.createUserWithEmailAndPassword(
      email: email,
      password: contrasenaTemporal,
    );
    final cuenta = credencial.user!;

    try {
      // Lo escribe la sesión principal (el super_admin): las reglas solo le
      // permiten a él crear el nodo de otro usuario con rol admin/super_admin.
      await _usuarioService.crearUsuario(
        Usuario(
          id: cuenta.uid,
          nombre: nombre,
          email: email,
          placa: '',
          rol: rol,
          fechaRegistro: DateTime.now(),
        ),
      );
    } catch (_) {
      await cuenta.delete();
      rethrow;
    } finally {
      await auth.signOut();
    }
    return cuenta.uid;
  }
}
