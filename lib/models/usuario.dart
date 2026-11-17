import '../utils/nombres.dart';

/// Rol de un usuario dentro de la app.
///
/// El valor [valor] es el string que se guarda en `usuarios/{uid}/rol`.
enum RolUsuario {
  /// Usuario normal (estudiante o docente; el tipo sale del correo).
  usuario('usuario', 'Usuario'),
  admin('admin', 'Admin'),
  superAdmin('super_admin', 'Super admin');

  const RolUsuario(this.valor, this.etiqueta);

  final String valor;

  /// Nombre para mostrar en pantalla.
  final String etiqueta;

  /// Roles que entran al panel de administración.
  bool get accedePanelAdmin =>
      this == RolUsuario.admin || this == RolUsuario.superAdmin;

  /// Convierte el valor guardado en Firebase. Cualquier valor desconocido o
  /// ausente se trata como [RolUsuario.usuario] (el rol con menos permisos).
  /// `estudiante` es el nombre anterior de ese rol y se lee igual.
  static RolUsuario fromValor(Object? valor) {
    for (final rol in RolUsuario.values) {
      if (rol.valor == valor) return rol;
    }
    return RolUsuario.usuario;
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
    this.marca = '',
    this.color = '',
    this.nombres = '',
    this.apellidos = '',
    this.rol = RolUsuario.usuario,
    this.fechaRegistro,
    this.ultimoAcceso,
  });

  /// UID de Firebase Auth; es la clave del nodo, no un campo dentro de él.
  final String id;

  /// Nombre completo ("nombres apellidos"); lo usan las pantallas del
  /// personal y las búsquedas.
  final String nombre;

  /// Por separado desde que el registro los pide así (vacíos en cuentas
  /// anteriores y en el personal).
  final String nombres;
  final String apellidos;
  final String email;
  final String placa;

  /// Marca y color de la moto (vacíos en cuentas anteriores y en el personal).
  final String marca;
  final String color;
  final RolUsuario rol;
  final DateTime? fechaRegistro;
  final DateTime? ultimoAcceso;

  /// Primer nombre + primer apellido, para el saludo ("Jhon Blanco").
  String get nombreCorto => nombres.isNotEmpty
      ? NombrePersona.corto(nombres, apellidos)
      : NombrePersona.cortoDesdeCompleto(nombre);

  bool get esAdmin => rol.accedePanelAdmin;
  bool get esSuperAdmin => rol == RolUsuario.superAdmin;

  factory Usuario.fromMap(String id, Map<dynamic, dynamic> map) {
    return Usuario(
      id: id,
      nombre: map['nombre']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      placa: map['placa']?.toString() ?? '',
      marca: map['marca']?.toString() ?? '',
      color: map['color']?.toString() ?? '',
      nombres: map['nombres']?.toString() ?? '',
      apellidos: map['apellidos']?.toString() ?? '',
      rol: RolUsuario.fromValor(map['rol']),
      fechaRegistro: _parseFecha(map['fechaRegistro']),
      ultimoAcceso: _parseFecha(map['ultimoAcceso']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'email': email,
      'placa': placa,
      if (marca.isNotEmpty) 'marca': marca,
      if (color.isNotEmpty) 'color': color,
      if (nombres.isNotEmpty) 'nombres': nombres,
      if (apellidos.isNotEmpty) 'apellidos': apellidos,
      'rol': rol.valor,
      'fechaRegistro': fechaRegistro?.toIso8601String(),
      'ultimoAcceso': ultimoAcceso?.toIso8601String(),
    };
  }

  static DateTime? _parseFecha(Object? valor) =>
      valor == null ? null : DateTime.tryParse(valor.toString());
}
