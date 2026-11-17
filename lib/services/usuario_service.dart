import 'package:firebase_database/firebase_database.dart';

import '../models/usuario.dart';

/// Acceso a `usuarios/{uid}` en Realtime Database.
///
/// No hay foto de perfil: Cloud Storage no está disponible en el plan
/// gratuito de Firebase (decisión: la app muestra la inicial del nombre).
class UsuarioService {
  UsuarioService({FirebaseDatabase? db})
    : _usuarios = (db ?? FirebaseDatabase.instance).ref('usuarios');

  final DatabaseReference _usuarios;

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

  /// Todos los usuarios, en vivo, ordenados por nombre. Solo lo puede leer
  /// un `super_admin` (reglas de seguridad).
  Stream<List<Usuario>> escucharUsuarios() => _usuarios.onValue.map((evento) {
    final valor = evento.snapshot.value;
    final usuarios = <Usuario>[
      if (valor is Map)
        for (final entrada in valor.entries)
          if (entrada.value is Map)
            Usuario.fromMap(entrada.key.toString(), entrada.value as Map),
    ];
    usuarios.sort(
      (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
    );
    return usuarios;
  });

  /// Solo un `super_admin` puede cambiar roles (reglas de seguridad).
  Future<void> cambiarRol(String uid, RolUsuario rol) =>
      _usuarios.child(uid).child('rol').set(rol.valor);

  /// Escribe el nodo completo del usuario (sobrescribe lo que haya).
  /// Con [aceptoPolitica], guarda además cuándo aceptó el tratamiento de
  /// datos, con la hora del servidor (Ley 1581 de 2012).
  Future<void> crearUsuario(Usuario usuario, {bool aceptoPolitica = false}) =>
      _usuarios.child(usuario.id).set({
        ...usuario.toMap(),
        if (aceptoPolitica) 'aceptoPoliticaEn': ServerValue.timestamp,
      });

  /// Guarda nombres, apellidos (y el nombre completo que se arma con ellos)
  /// y los datos de la moto, ya normalizados.
  Future<void> actualizarPerfil(
    String uid, {
    required String nombres,
    required String apellidos,
    required String placa,
    required String marca,
    required String color,
  }) {
    return _usuarios.child(uid).update({
      'nombres': nombres,
      'apellidos': apellidos,
      'nombre': '$nombres $apellidos',
      'placa': placa,
      'marca': marca,
      'color': color,
    });
  }

  Future<void> registrarAcceso(String uid) => _usuarios.child(uid).update({
    'ultimoAcceso': DateTime.now().toIso8601String(),
  });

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
