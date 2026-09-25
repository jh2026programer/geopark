import 'dart:io';

import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/usuario.dart';

/// Acceso a `usuarios/{uid}` en Realtime Database y a las fotos de perfil
/// en Storage.
class UsuarioService {
  UsuarioService({FirebaseDatabase? db, FirebaseStorage? storage})
    : _usuarios = (db ?? FirebaseDatabase.instance).ref('usuarios'),
      _storage = storage ?? FirebaseStorage.instance;

  final DatabaseReference _usuarios;
  final FirebaseStorage _storage;

  /// Devuelve `null` si el usuario no tiene nodo en la base de datos.
  Future<Usuario?> obtenerUsuario(String uid) async {
    final snapshot = await _usuarios.child(uid).get();
    if (!snapshot.exists) return null;
    return Usuario.fromMap(uid, snapshot.value as Map);
  }

  /// Lee solo `usuarios/{uid}/rol`.
  Future<RolUsuario> obtenerRol(String uid) async {
    final snapshot = await _usuarios.child(uid).child('rol').get();
    return RolUsuario.fromValor(snapshot.value);
  }

  /// Única regla para decidir si el usuario entra al panel de administración:
  /// según su `rol` en la base de datos (`admin` o `super_admin`), nunca por
  /// el dominio del correo. Si el rol no se puede leer, devuelve `false`
  /// (panel de estudiante, el de menos permisos).
  Future<bool> tieneAccesoAdmin(String uid) async {
    try {
      final rol = await obtenerRol(uid);
      return rol.accedePanelAdmin;
    } catch (_) {
      return false;
    }
  }

  /// Escribe el nodo completo del usuario (sobrescribe lo que haya).
  Future<void> crearUsuario(Usuario usuario) =>
      _usuarios.child(usuario.id).set(usuario.toMap());

  /// Si [fotoUrl] es `null` no se modifica la foto actual.
  Future<void> actualizarPerfil(
    String uid, {
    required String nombre,
    required String placa,
    String? fotoUrl,
  }) {
    return _usuarios.child(uid).update({
      'nombre': nombre,
      'placa': placa,
      if (fotoUrl != null) 'fotoUrl': fotoUrl,
    });
  }

  Future<void> registrarAcceso(String uid) => _usuarios.child(uid).update({
    'ultimoAcceso': DateTime.now().toIso8601String(),
  });

  Future<void> limpiarDispositivo(String uid) =>
      _usuarios.child(uid).update({'dispositivoId': null});

  /// Sube la imagen a `usuarios/{uid}/perfil_<timestamp>.jpg` en Storage y
  /// devuelve su URL de descarga.
  Future<String> subirFotoPerfil(String uid, File imagen) async {
    final ref = _storage
        .ref()
        .child('usuarios')
        .child(uid)
        .child('perfil_${DateTime.now().millisecondsSinceEpoch}.jpg');

    await ref.putFile(imagen);
    return ref.getDownloadURL();
  }

  /// Las notificaciones se guardan como lista en
  /// `usuarios/{uid}/notificaciones`. Si el nodo no existe o no es una lista,
  /// devuelve una lista vacía.
  Future<List<Map<String, dynamic>>> obtenerNotificaciones(String uid) async {
    final snapshot = await _usuarios.child(uid).child('notificaciones').get();
    final valor = snapshot.value;
    if (!snapshot.exists || valor is! List) return [];

    return [
      for (final item in valor)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<void> guardarNotificaciones(
    String uid,
    List<Map<String, dynamic>> notificaciones,
  ) => _usuarios.child(uid).child('notificaciones').set(notificaciones);
}
