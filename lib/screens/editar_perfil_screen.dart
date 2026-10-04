import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/correo_institucional.dart';
import '../utils/nombres.dart';
import '../utils/placa.dart';
import '../services/auth_service.dart';
import '../services/usuario_service.dart';
import '../widgets/boton_volver.dart';

class EditarPerfilScreen extends StatefulWidget {
  /// Nombre completo (para la cabecera y para precargar el formulario de
  /// las cuentas que todavía no tienen nombres y apellidos por separado).
  final String nombre;
  final String nombres;
  final String apellidos;
  final String correo;
  final String placa;

  /// Recibe el nombre completo, el nombre corto (saludo) y la placa.
  final void Function(String nombre, String nombreCorto, String placa)
  onGuardar;

  const EditarPerfilScreen({
    super.key,
    required this.nombre,
    this.nombres = '',
    this.apellidos = '',
    required this.correo,
    required this.placa,
    required this.onGuardar,
  });

  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  late TextEditingController nombresController;
  late TextEditingController apellidosController;
  late TextEditingController placaController;
  bool _isLoading = false;
  final _authService = AuthService();
  final _usuarioService = UsuarioService();

  @override
  void initState() {
    super.initState();
    final (nombres, apellidos) = widget.nombres.isNotEmpty
        ? (widget.nombres, widget.apellidos)
        : NombrePersona.separar(widget.nombre);
    nombresController = TextEditingController(text: nombres);
    apellidosController = TextEditingController(text: apellidos);
    placaController = TextEditingController(text: widget.placa);
  }

  @override
  void dispose() {
    nombresController.dispose();
    apellidosController.dispose();
    placaController.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final error =
        NombrePersona.validar(nombresController.text, 'nombres') ??
        NombrePersona.validar(apellidosController.text, 'apellidos') ??
        PlacaMoto.validar(placaController.text);
    if (error != null) {
      _mostrarError(error);
      return;
    }
    final nombres = NombrePersona.normalizar(nombresController.text);
    final apellidos = NombrePersona.normalizar(apellidosController.text);
    final nuevaPlaca = PlacaMoto.normalizar(placaController.text);

    setState(() => _isLoading = true);

    try {
      final userId = _authService.usuarioActual?.uid;
      if (userId == null) {
        _mostrarError('Usuario no autenticado');
        return;
      }

      await _usuarioService.actualizarPerfil(
        userId,
        nombres: nombres,
        apellidos: apellidos,
        placa: nuevaPlaca,
      );

      // Notificar a Perfil e Inicio (saludo).
      widget.onGuardar(
        '$nombres $apellidos',
        NombrePersona.corto(nombres, apellidos),
        nuevaPlaca,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Perfil actualizado'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      _mostrarError('Error al guardar: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _campo({
    required String etiqueta,
    required IconData icono,
    required TextEditingController controller,
    required String hint,
    TextCapitalization capitalizacion = TextCapitalization.none,
    List<TextInputFormatter>? formateadores,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            color: Color(0xFF3D6E9E),
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFF13131F),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            children: [
              Icon(icono, color: const Color(0xFF2171E5), size: 16),
              const SizedBox(width: 9),
              Expanded(
                child: TextField(
                  controller: controller,
                  textCapitalization: capitalizacion,
                  inputFormatters: formateadores,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(color: Color(0xFF2A3A50)),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inicial = widget.nombre.isNotEmpty
        ? widget.nombre[0].toUpperCase()
        : 'U';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Column(
        children: [
          // Topbar
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Botón volver
                    const BotonVolver(color: Color(0xFF4A7FA5)),
                    const SizedBox(height: 8),
                    const Text(
                      'Editar perfil',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Actualiza tu información',
                      style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Body
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Avatar edit area
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
                    child: Column(
                      children: [
                        // Sin foto de perfil (Storage no está disponible en
                        // el plan gratuito): se muestra la inicial del nombre.
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF1A5CB0), Color(0xFF0D2D6E)],
                            ),
                            border: Border.all(
                              color: const Color(0xFF2171E5).withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              inicial,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.nombre,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${CorreoInstitucional.tipo(widget.correo)?.etiqueta ?? 'Usuario'} UTS · ${widget.correo}',
                          style: const TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Formulario
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _campo(
                          etiqueta: 'NOMBRES',
                          icono: Icons.person_outline,
                          controller: nombresController,
                          hint: 'Ej. Juan Carlos',
                          capitalizacion: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                        _campo(
                          etiqueta: 'APELLIDOS',
                          icono: Icons.badge_outlined,
                          controller: apellidosController,
                          hint: 'Ej. Pérez Gómez',
                          capitalizacion: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                        // Campo Correo institucional (bloqueado)
                        const Text(
                          'CORREO INSTITUCIONAL',
                          style: TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF13131F),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.email_outlined,
                                color: Color(0xFF2A3A50),
                                size: 16,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  widget.correo,
                                  style: const TextStyle(
                                    color: Color(0xFF2A3A50),
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.lock,
                                color: Color(0xFF2A3A50),
                                size: 13,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'El correo institucional no se puede modificar',
                          style: TextStyle(
                            color: Color(0xFF2A3A50),
                            fontSize: 9,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _campo(
                          etiqueta: 'PLACA DE MOTOCICLETA',
                          icono: Icons.two_wheeler,
                          controller: placaController,
                          hint: 'Ej. JHD65W',
                          formateadores: PlacaMoto.formateadores,
                          capitalizacion: TextCapitalization.characters,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '3 letras, 2 números y 1 letra (JHD65W o JHD-65W)',
                          style: TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Botón Guardar
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _guardar,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2171E5),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.save,
                                        color: Colors.white,
                                        size: 17,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Guardar cambios',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
