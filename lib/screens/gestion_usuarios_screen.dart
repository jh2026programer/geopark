import 'package:flutter/material.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/cuentas_service.dart';
import '../services/usuario_service.dart';
import '../utils/correo_institucional.dart';

/// Gestión de cuentas, solo para `super_admin`: ver todas las cuentas,
/// cambiar roles y crear cuentas de admin / super_admin.
class GestionUsuariosScreen extends StatefulWidget {
  const GestionUsuariosScreen({super.key});

  @override
  State<GestionUsuariosScreen> createState() => _GestionUsuariosScreenState();
}

class _GestionUsuariosScreenState extends State<GestionUsuariosScreen> {
  static const _fondo = Color(0xFF0A0A0F);
  static const _tarjeta = Color(0xFF132952);
  static const _azul = Color(0xFF2171E5);
  static const _textoSuave = Color(0xFF5B9BD5);

  final _usuarioService = UsuarioService();
  final _cuentasService = CuentasService();
  final _authService = AuthService();

  late final Stream<List<Usuario>> _usuarios = _usuarioService
      .escucharUsuarios();
  String _busqueda = '';
  RolUsuario? _filtroRol; // null = todos

  static Color _colorRol(RolUsuario rol) => switch (rol) {
    RolUsuario.estudiante => _azul,
    RolUsuario.admin => const Color(0xFFF59E0B),
    RolUsuario.superAdmin => const Color(0xFFA78BFA),
  };

  /// "Estudiante"/"Docente" para usuarios normales; el rol para el personal.
  static String _descripcion(Usuario u) => u.rol == RolUsuario.estudiante
      ? (CorreoInstitucional.tipo(u.email)?.etiqueta ?? 'Usuario')
      : u.rol.etiqueta;

  List<Usuario> _filtrar(List<Usuario> usuarios) {
    final busqueda = _busqueda.trim().toLowerCase();
    return usuarios.where((u) {
      if (_filtroRol != null && u.rol != _filtroRol) return false;
      if (busqueda.isEmpty) return true;
      return u.nombre.toLowerCase().contains(busqueda) ||
          u.email.toLowerCase().contains(busqueda);
    }).toList();
  }

  void _mensaje(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  // ---- Cambiar rol -----------------------------------------------------------

  void _elegirRol(Usuario usuario) {
    if (usuario.id == _authService.usuarioActual?.uid) {
      _mensaje(
        'No puedes cambiar tu propio rol (evita quedarte sin super admin).',
        error: true,
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text(
                'Rol de ${usuario.nombre.isEmpty ? usuario.email : usuario.nombre}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final rol in RolUsuario.values)
              ListTile(
                leading: Icon(
                  rol == usuario.rol
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: _colorRol(rol),
                ),
                title: Text(
                  rol.etiqueta,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  switch (rol) {
                    RolUsuario.estudiante => 'Reserva espacios',
                    RolUsuario.admin => 'Escanea QR y gestiona reservas',
                    RolUsuario.superAdmin =>
                      'Todo lo anterior + gestión de cuentas y espacios',
                  },
                  style: const TextStyle(color: _textoSuave, fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(context);
                  if (rol != usuario.rol) _confirmarCambioRol(usuario, rol);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmarCambioRol(Usuario usuario, RolUsuario nuevoRol) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cambiar rol',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '¿Cambiar a ${usuario.email} de ${usuario.rol.etiqueta} a '
          '${nuevoRol.etiqueta}?'
          '${nuevoRol == RolUsuario.superAdmin ? '\n\nPodrá crear cuentas, cambiar roles y administrar espacios.' : ''}',
          style: const TextStyle(color: Color(0xFF9AB8D4)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Color(0xFF3D6E9E)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _azul),
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _usuarioService.cambiarRol(usuario.id, nuevoRol);
                _mensaje('✅ Rol actualizado a ${nuevoRol.etiqueta}');
              } catch (e) {
                _mensaje('No se pudo cambiar el rol: $e', error: true);
              }
            },
            child: const Text(
              'Cambiar',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Crear cuenta ----------------------------------------------------------

  void _crearCuenta() {
    final nombreCtrl = TextEditingController();
    final correoCtrl = TextEditingController();
    final contrasenaCtrl = TextEditingController();
    var rol = RolUsuario.admin;
    var guardando = false;
    String? error;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> guardar() async {
            final nombre = nombreCtrl.text.trim();
            final correo = correoCtrl.text.trim();
            final contrasena = contrasenaCtrl.text;
            if (nombre.isEmpty) {
              setDialogState(() => error = 'Escribe el nombre');
              return;
            }
            if (!CorreoInstitucional.esValido(correo)) {
              setDialogState(() => error = CorreoInstitucional.mensajeError);
              return;
            }
            if (contrasena.length < 6) {
              setDialogState(
                () => error = 'La contraseña debe tener mínimo 6 caracteres',
              );
              return;
            }
            setDialogState(() {
              guardando = true;
              error = null;
            });
            try {
              await _cuentasService.crearCuentaPersonal(
                nombre: nombre,
                email: correo,
                contrasenaTemporal: contrasena,
                rol: rol,
              );
              if (context.mounted) Navigator.pop(context);
              _mensaje('✅ Cuenta de ${rol.etiqueta} creada para $correo');
            } on FirebaseAuthException catch (e) {
              setDialogState(() {
                guardando = false;
                error = switch (e.code) {
                  'email-already-in-use' => 'Ya existe una cuenta con ese correo',
                  'invalid-email' => 'Correo electrónico inválido',
                  'weak-password' => 'La contraseña es muy débil',
                  _ => e.message ?? 'No se pudo crear la cuenta',
                };
              });
            } catch (e) {
              setDialogState(() {
                guardando = false;
                error = 'No se pudo crear la cuenta: $e';
              });
            }
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A2A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Crear cuenta de personal',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _campo(nombreCtrl, 'Nombre completo', Icons.person_outline),
                  const SizedBox(height: 10),
                  _campo(
                    correoCtrl,
                    'Correo institucional',
                    Icons.email_outlined,
                    teclado: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 10),
                  _campo(
                    contrasenaCtrl,
                    'Contraseña temporal',
                    Icons.lock_outline,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Compártela con la persona; podrá cambiarla en Configuración.',
                    style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 10),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final opcion in [
                        RolUsuario.admin,
                        RolUsuario.superAdmin,
                      ])
                        ChoiceChip(
                          label: Text(opcion.etiqueta),
                          selected: rol == opcion,
                          onSelected: guardando
                              ? null
                              : (_) => setDialogState(() => rol = opcion),
                          selectedColor: _colorRol(opcion),
                          backgroundColor: const Color(0xFF0F0F17),
                          labelStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: const TextStyle(
                        color: Color(0xFFF87171),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: guardando ? null : () => Navigator.pop(context),
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: Color(0xFF3D6E9E)),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _azul),
                onPressed: guardando ? null : guardar,
                child: guardando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Crear',
                        style: TextStyle(color: Colors.white),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _campo(
    TextEditingController controlador,
    String etiqueta,
    IconData icono, {
    TextInputType? teclado,
  }) {
    return TextField(
      controller: controlador,
      keyboardType: teclado,
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        isDense: true,
        labelText: etiqueta,
        labelStyle: const TextStyle(color: _textoSuave, fontSize: 12),
        prefixIcon: Icon(icono, color: _textoSuave, size: 18),
        filled: true,
        fillColor: const Color(0xFF0F0F17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ---- Pantalla ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fondo,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _crearCuenta,
        backgroundColor: _azul,
        icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
        label: const Text(
          'Crear cuenta',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: StreamBuilder<List<Usuario>>(
        stream: _usuarios,
        builder: (context, snapshot) {
          final todos = snapshot.data ?? const <Usuario>[];
          final visibles = _filtrar(todos);
          return Column(
            children: [
              _encabezado(todos),
              Expanded(
                child: snapshot.hasError
                    ? _vacio(
                        Icons.error_outline,
                        'No se pudieron cargar las cuentas.\n${snapshot.error}',
                      )
                    : !snapshot.hasData
                    ? const Center(
                        child: CircularProgressIndicator(color: _azul),
                      )
                    : visibles.isEmpty
                    ? _vacio(Icons.search_off, 'No hay cuentas que coincidan.')
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
                        itemCount: visibles.length,
                        itemBuilder: (context, i) => _fila(visibles[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _encabezado(List<Usuario> todos) {
    int cuantos(RolUsuario? rol) =>
        rol == null ? todos.length : todos.where((u) => u.rol == rol).length;

    return Container(
      color: const Color(0xFF0D1B3E),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gestión de cuentas',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${todos.length} cuentas · Toca una para cambiar su rol',
                style: const TextStyle(color: _textoSuave, fontSize: 10),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _busqueda = v),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Buscar por nombre o correo',
                  hintStyle: const TextStyle(
                    color: Color(0xFF3D6E9E),
                    fontSize: 12,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: _textoSuave,
                    size: 18,
                  ),
                  filled: true,
                  fillColor: const Color(0xFF1A1A2A),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final rol in <RolUsuario?>[null, ...RolUsuario.values])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            '${rol?.etiqueta ?? 'Todos'} · ${cuantos(rol)}',
                          ),
                          selected: _filtroRol == rol,
                          onSelected: (_) => setState(() => _filtroRol = rol),
                          selectedColor: rol == null ? _azul : _colorRol(rol),
                          backgroundColor: const Color(0xFF1A1A2A),
                          labelStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                          side: BorderSide(color: _azul.withOpacity(0.35)),
                          showCheckmark: false,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fila(Usuario usuario) {
    final color = _colorRol(usuario.rol);
    final esYo = usuario.id == _authService.usuarioActual?.uid;
    final nombre = usuario.nombre.isEmpty ? '(sin nombre)' : usuario.nombre;

    return GestureDetector(
      onTap: () => _elegirRol(usuario),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _tarjeta,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: color.withOpacity(0.2),
              child: Text(
                nombre[0].toUpperCase(),
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    esYo ? '$nombre (tú)' : nombre,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    usuario.email,
                    style: const TextStyle(color: _textoSuave, fontSize: 10),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                border: Border.all(color: color.withOpacity(0.35)),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                _descripcion(usuario),
                style: TextStyle(
                  color: color,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vacio(IconData icono, String texto) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, color: const Color(0xFF3D6E9E), size: 36),
            const SizedBox(height: 10),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textoSuave, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
