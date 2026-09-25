import 'package:firebase_auth/firebase_auth.dart';

// Las pantallas usan estos tipos (p. ej. `on FirebaseAuthException`) sin
// importar firebase_auth directamente.
export 'package:firebase_auth/firebase_auth.dart'
    show FirebaseAuthException, User;

/// Acceso a Firebase Auth.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  User? get usuarioActual => _auth.currentUser;

  Stream<User?> cambiosDeSesion() => _auth.authStateChanges();

  Future<User?> iniciarSesion(String email, String password) async {
    final credencial = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credencial.user;
  }

  /// Crea la cuenta en Firebase Auth y devuelve su UID.
  Future<String> registrar(String email, String password) async {
    final credencial = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credencial.user!.uid;
  }

  Future<void> cerrarSesion() => _auth.signOut();

  Future<void> enviarCorreoRecuperacion(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  /// Reautentica con [actual] y cambia la contraseña a [nueva].
  Future<void> cambiarContrasena({
    required String actual,
    required String nueva,
  }) async {
    final usuario = _auth.currentUser;
    if (usuario == null) throw StateError('No hay usuario autenticado');

    final credencial = EmailAuthProvider.credential(
      email: usuario.email!,
      password: actual,
    );
    await usuario.reauthenticateWithCredential(credencial);
    await usuario.updatePassword(nueva);
  }
}
