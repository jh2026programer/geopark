import 'dart:async';
import 'package:flutter/material.dart';
import '../models/suspension.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/cuentas_service.dart';
import '../services/reloj_servidor.dart';
import '../services/suspension_service.dart';
import '../services/usuario_service.dart';
import '../utils/correo_institucional.dart';
import '../theme/paleta.dart';

/// Gestión de cuentas, solo para `super_admin`: ver todas las cuentas,
/// cambiar roles y crear cuentas de admin / super_admin.
class GestionUsuariosScreen extends StatefulWidget {
  const GestionUsuariosScreen({super.key});

  @override
  State<GestionUsuariosScreen> createState() => _GestionUsuariosScreenState();
}

class _GestionUsuariosScreenState extends State<GestionUsuariosScreen> {
  Color get _fondo => context.paleta.fondo;
  Color get _tarjeta => context.paleta.destacada;
  Color get _azul => context.paleta.primario;
  Color get _textoSuave => context.paleta.primarioClaro;

  final _usuarioService = UsuarioService();
  final _cuentasService = CuentasService();
  final _authService = AuthService();

  final _suspensionService = SuspensionService();

  /// Suspensiones por uid (vigentes o vencidas), en vivo.
  Map<String, Suspension> _suspensiones = {};
  StreamSubscription<Map<String, Suspension>>? _suscripcionSuspensiones;

  @override
  void initState() {
    super.initState();
    _suscripcionSuspensiones = _suspensionService.escucharSuspensiones().listen(
      (mapa) {
        if (mounted) setState(() => _suspensiones = mapa);
      },
      onError: (e) => print("Error leyendo suspensiones: $e"),
    );
  }

  @override
  void dispose() {
    _suscripcionSuspensiones?.cancel();
    super.dispose();
  }

  /// La suspensión vigente de [uid], o `null`.
  Suspension? _suspensionVigente(String uid) {
    final s = _suspensiones[uid];
    return (s != null && s.vigenteEn(RelojServidor.ahora())) ? s : null;
  }

  late final Stream<List<Usuario>> _usuarios = _usuarioService
      .escucharUsuarios();
  String _busqueda = '';
  RolUsuario? _filtroRol; // null = todos

  Color _colorRol(RolUsuario rol) => switch (rol) {
    RolUsuario.usuario => _azul,
    RolUsuario.admin => context.paleta.aviso,
    RolUsuario.superAdmin => context.paleta.morado,
  };

  /// "Estudiante"/"Docente" para usuarios normales; el rol para el personal.
  static String _descripcion(Usuario u) => u.rol == RolUsuario.usuario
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
    // Los usuarios del parqueadero (estudiantes y docentes) no cambian de
    // rol (el personal se crea con "Crear cuenta"); a ellos se les puede
    // suspender.
    if (usuario.rol == RolUsuario.usuario) {
      _gestionarSuspension(usuario);
      return;
    }
    if (usuario.id == _authService.usuarioActual?.uid) {
      _mensaje(
        'No puedes cambiar tu propio rol (evita quedarte sin super admin).',
        error: true,
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: context.paleta.superficie,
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
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final rol in [RolUsuario.admin, RolUsuario.superAdmin])
              ListTile(
                leading: Icon(
                  rol == usuario.rol
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: _colorRol(rol),
                ),
                title: Text(
                  rol.etiqueta,
                  style: TextStyle(color: context.paleta.texto),
                ),
                subtitle: Text(
                  rol == RolUsuario.admin
                      ? 'Escanea QR y gestiona reservas'
                      : 'Además gestiona cuentas, espacios y override',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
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
        backgroundColor: context.paleta.superficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cambiar rol',
          style: TextStyle(
            color: context.paleta.texto,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '¿Cambiar a ${usuario.email} de ${usuario.rol.etiqueta} a '
          '${nuevoRol.etiqueta}?'
          '${nuevoRol == RolUsuario.superAdmin ? '\n\nPodrá crear cuentas, cambiar roles y administrar espacios.' : ''}',
          style: TextStyle(color: context.paleta.textoSecundario),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancelar',
              style: TextStyle(color: context.paleta.textoTenue),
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
            child: Text(
              'Cambiar',
              style: TextStyle(color: context.paleta.sobrePrimario),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Suspender / revocar ---------------------------------------------------

  /// Diálogo que exige un motivo. Devuelve `null` si se cancela.
  Future<String?> _pedirMotivo(
    String titulo,
    String descripcion,
    String boton,
  ) {
    final controlador = TextEditingController();
    String? error;
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: context.paleta.superficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            titulo,
            style: TextStyle(
              color: context.paleta.texto,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                descripcion,
                style: TextStyle(
                  color: context.paleta.textoSecundario,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controlador,
                maxLines: 2,
                style: TextStyle(color: context.paleta.texto, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Escribe el motivo (lo verá el usuario)',
                  hintStyle: TextStyle(
                    color: context.paleta.textoTenue,
                    fontSize: 12,
                  ),
                  errorText: error,
                  filled: true,
                  fillColor: context.paleta.superficieAlta,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancelar',
                style: TextStyle(color: context.paleta.textoTenue),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _azul),
              onPressed: () {
                final motivo = controlador.text.trim();
                if (motivo.length < 5) {
                  setDialogState(
                    () => error = 'Escribe un motivo (mínimo 5 caracteres)',
                  );
                  return;
                }
                Navigator.pop(context, motivo);
              },
              child: Text(
                boton,
                style: TextStyle(color: context.paleta.sobrePrimario),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _gestionarSuspension(Usuario usuario) {
    final suspension = _suspensionVigente(usuario.id);
    final nombre = usuario.nombre.isEmpty ? usuario.email : usuario.nombre;
    showModalBottomSheet(
      context: context,
      backgroundColor: context.paleta.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text(
                nombre,
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                suspension == null
                    ? 'Cuenta activa. Si la suspendes, podrá entrar a la app '
                          'pero no reservar. Si tiene una reserva sin usar, se '
                          'cancela; si su moto está adentro, puede salir.'
                    : 'Suspendida ${suspension.textoHasta}.\nMotivo: '
                          '${suspension.motivo}',
                style: TextStyle(color: _textoSuave, fontSize: 11),
              ),
            ),
            if (suspension == null)
              for (final duracion in DuracionSuspension.values)
                ListTile(
                  leading: Icon(Icons.block, color: context.paleta.errorTexto),
                  title: Text(
                    'Suspender · ${duracion.etiqueta}',
                    style: TextStyle(color: context.paleta.texto),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _suspender(usuario, duracion);
                  },
                )
            else
              ListTile(
                leading: Icon(Icons.lock_open, color: context.paleta.exito),
                title: Text(
                  'Quitar suspensión',
                  style: TextStyle(color: context.paleta.texto),
                ),
                subtitle: Text(
                  'Podrá volver a reservar de inmediato.',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _revocar(usuario);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _suspender(Usuario usuario, DuracionSuspension duracion) async {
    final motivo = await _pedirMotivo(
      'Suspender · ${duracion.etiqueta}',
      'La cuenta ${usuario.email} no podrá reservar '
          '${duracion.duracion == null ? 'hasta que quites la suspensión' : 'durante ${duracion.etiqueta}'}.',
      'Suspender',
    );
    if (motivo == null) return;
    try {
      await _suspensionService.suspender(
        uid: usuario.id,
        duracion: duracion,
        motivo: motivo,
        superAdminId: _authService.usuarioActual?.uid ?? '',
      );
      _mensaje('🚫 Cuenta suspendida (${duracion.etiqueta})');
    } catch (e) {
      _mensaje('No se pudo suspender: $e', error: true);
    }
  }

  Future<void> _revocar(Usuario usuario) async {
    final motivo = await _pedirMotivo(
      'Quitar suspensión',
      '${usuario.email} podrá volver a reservar.',
      'Quitar',
    );
    if (motivo == null) return;
    try {
      await _suspensionService.revocar(
        uid: usuario.id,
        motivo: motivo,
        superAdminId: _authService.usuarioActual?.uid ?? '',
      );
      _mensaje('✅ Suspensión quitada');
    } catch (e) {
      _mensaje('No se pudo quitar la suspensión: $e', error: true);
    }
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
                  'email-already-in-use' =>
                    'Ya existe una cuenta con ese correo',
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
            backgroundColor: context.paleta.superficie,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Crear cuenta de personal',
              style: TextStyle(
                color: context.paleta.texto,
                fontWeight: FontWeight.bold,
              ),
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
                  Text(
                    'Compártela con la persona; podrá cambiarla en Configuración.',
                    style: TextStyle(
                      color: context.paleta.textoTenue,
                      fontSize: 10,
                    ),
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
                          backgroundColor: context.paleta.superficieAlta,
                          labelStyle: TextStyle(
                            color: context.paleta.texto,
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
                      style: TextStyle(
                        color: context.paleta.errorTexto,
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
                child: Text(
                  'Cancelar',
                  style: TextStyle(color: context.paleta.textoTenue),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _azul),
                onPressed: guardando ? null : guardar,
                child: guardando
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.paleta.sobrePrimario,
                        ),
                      )
                    : Text(
                        'Crear',
                        style: TextStyle(color: context.paleta.sobrePrimario),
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
      style: TextStyle(color: context.paleta.texto, fontSize: 13),
      decoration: InputDecoration(
        isDense: true,
        labelText: etiqueta,
        labelStyle: TextStyle(color: _textoSuave, fontSize: 12),
        prefixIcon: Icon(icono, color: _textoSuave, size: 18),
        filled: true,
        fillColor: context.paleta.superficieAlta,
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
        icon: Icon(Icons.person_add_alt_1, color: context.paleta.sobrePrimario),
        label: Text(
          'Crear cuenta',
          style: TextStyle(
            color: context.paleta.sobrePrimario,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: StreamBuilder<List<Usuario>>(
        stream: _usuarios,
        builder: (context, snapshot) {
          final todos = snapshot.data ?? <Usuario>[];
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
                    ? Center(child: CircularProgressIndicator(color: _azul))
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
      color: context.paleta.cabecera,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${todos.length} cuentas · Toca un usuario para suspenderlo o '
                'una cuenta de personal para cambiar su rol',
                style: TextStyle(color: _textoSuave, fontSize: 10),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _busqueda = v),
                style: TextStyle(color: context.paleta.texto, fontSize: 13),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Buscar por nombre o correo',
                  hintStyle: TextStyle(
                    color: context.paleta.textoTenue,
                    fontSize: 12,
                  ),
                  prefixIcon: Icon(Icons.search, color: _textoSuave, size: 18),
                  filled: true,
                  fillColor: context.paleta.superficie,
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
                          backgroundColor: context.paleta.superficie,
                          labelStyle: TextStyle(
                            color: context.paleta.texto,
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
                    style: TextStyle(
                      color: context.paleta.texto,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    usuario.email,
                    style: TextStyle(color: _textoSuave, fontSize: 10),
                  ),
                  if (_suspensionVigente(usuario.id) case final s?)
                    Text(
                      '🚫 Suspendida ${s.textoHasta}',
                      style: TextStyle(
                        color: context.paleta.errorTexto,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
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
            Icon(icono, color: context.paleta.textoTenue, size: 36),
            const SizedBox(height: 10),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(color: _textoSuave, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
