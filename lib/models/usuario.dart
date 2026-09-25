/// Rol de un usuario dentro de la app.
///
/// El valor [valor] es el string que se guarda en `usuarios/{uid}/rol`.
enum RolUsuario {
  estudiante('estudiante'),
  admin('admin'),
  superAdmin('super_admin');

  const RolUsuario(this.valor);

  final String valor;

  /// Roles que entran al panel de administración.
  bool get accedePanelAdmin =>
      this == RolUsuario.admin || this == RolUsuario.superAdmin;

  /// Convierte el valor guardado en Firebase. Cualquier valor desconocido o
  /// ausente se trata como [RolUsuario.estudiante] (el rol con menos permisos).
  static RolUsuario fromValor(Object? valor) {
    for (final rol in RolUsuario.values) {
      if (rol.valor == valor) return rol;
    }
    return RolUsuario.estudiante;
  }
}

/// Usuario registrado, tal como se guarda en `usuarios/{uid}`.
///
/// Las notificaciones (`usuarios/{uid}/notificaciones`) no forman parte de
/// este modelo.
class Usuario {
  const Usuario({
    required this.id,
    required this.nombre,
    required this.email,
    required this.placa,
    this.rol = RolUsuario.estudiante,
    this.fechaRegistro,
    this.ultimoAcceso,
    this.dispositivoId,
    this.fotoUrl,
  });

  /// UID de Firebase Auth; es la clave del nodo, no un campo dentro de él.
  final String id;
  final String nombre;
  final String email;
  final String placa;
  final RolUsuario rol;
  final DateTime? fechaRegistro;
  final DateTime? ultimoAcceso;
  final String? dispositivoId;
  final String? fotoUrl;

  bool get esAdmin => rol.accedePanelAdmin;
  bool get esSuperAdmin => rol == RolUsuario.superAdmin;

  factory Usuario.fromMap(String id, Map<dynamic, dynamic> map) {
    return Usuario(
      id: id,
      nombre: map['nombre']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      placa: map['placa']?.toString() ?? '',
      rol: RolUsuario.fromValor(map['rol']),
      fechaRegistro: _parseFecha(map['fechaRegistro']),
      ultimoAcceso: _parseFecha(map['ultimoAcceso']),
      dispositivoId: map['dispositivoId']?.toString(),
      fotoUrl: map['fotoUrl']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'email': email,
      'placa': placa,
      'rol': rol.valor,
      'fechaRegistro': fechaRegistro?.toIso8601String(),
      'ultimoAcceso': ultimoAcceso?.toIso8601String(),
      'dispositivoId': dispositivoId,
      'fotoUrl': fotoUrl,
    };
  }

  static DateTime? _parseFecha(Object? valor) =>
      valor == null ? null : DateTime.tryParse(valor.toString());
}
