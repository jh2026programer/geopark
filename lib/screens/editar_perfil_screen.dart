import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/correo_institucional.dart';
import '../utils/moto.dart';
import '../utils/nombres.dart';
import '../utils/placa.dart';
import '../services/auth_service.dart';
import '../services/usuario_service.dart';
import '../widgets/boton_volver.dart';
import '../theme/paleta.dart';

class EditarPerfilScreen extends StatefulWidget {
  /// Nombre completo (para la cabecera y para precargar el formulario de
  /// las cuentas que todavía no tienen nombres y apellidos por separado).
  final String nombre;
  final String nombres;
  final String apellidos;
  final String correo;
  final String placa;
  final String marca;
  final String color;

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
    this.marca = '',
    this.color = '',
    required this.onGuardar,
  });

  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  late TextEditingController nombresController;
  late TextEditingController apellidosController;
  late TextEditingController placaController;
  late TextEditingController marcaController;
  late TextEditingController colorController;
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
    marcaController = TextEditingController(text: widget.marca);
    colorController = TextEditingController(text: widget.color);
  }

  @override
  void dispose() {
    nombresController.dispose();
    apellidosController.dispose();
    placaController.dispose();
    marcaController.dispose();
    colorController.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final error =
        NombrePersona.validar(nombresController.text, 'nombres') ??
        NombrePersona.validar(apellidosController.text, 'apellidos') ??
        PlacaMoto.validar(placaController.text) ??
        DatosMoto.validarMarca(marcaController.text) ??
        DatosMoto.validarColor(colorController.text);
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
        marca: DatosMoto.normalizar(marcaController.text),
        color: DatosMoto.normalizar(colorController.text),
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
          style: TextStyle(
            color: context.paleta.textoTenue,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: context.paleta.superficieAlta,
            border: Border.all(color: context.paleta.texto.withOpacity(0.08)),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            children: [
              Icon(icono, color: context.paleta.primario, size: 16),
              const SizedBox(width: 9),
              Expanded(
                child: TextField(
                  controller: controller,
                  textCapitalization: capitalizacion,
                  inputFormatters: formateadores,
                  style: TextStyle(color: context.paleta.texto, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(color: context.paleta.deshabilitado),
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
      backgroundColor: context.paleta.fondo,
      body: Column(
        children: [
          // Topbar
          Container(
            width: double.infinity,
            decoration: BoxDecoration(color: context.paleta.cabecera),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Botón volver
                    BotonVolver(color: context.paleta.textoAtenuado),
                    const SizedBox(height: 8),
                    Text(
                      'Editar perfil',
                      style: TextStyle(
                        color: context.paleta.texto,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Actualiza tu información',
                      style: TextStyle(
                        color: context.paleta.textoTenue,
                        fontSize: 11,
                      ),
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
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                context.paleta.degradadoA,
                                context.paleta.degradadoB,
                              ],
                            ),
                            border: Border.all(
                              color: context.paleta.primario.withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              inicial,
                              style: TextStyle(
                                color: context.paleta.sobrePrimario,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.nombre,
                          style: TextStyle(
                            color: context.paleta.texto,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${CorreoInstitucional.tipo(widget.correo)?.etiqueta ?? 'Usuario'} UTS · ${widget.correo}',
                          style: TextStyle(
                            color: context.paleta.textoTenue,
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
                        Text(
                          'CORREO INSTITUCIONAL',
                          style: TextStyle(
                            color: context.paleta.textoTenue,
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
                            color: context.paleta.superficieAlta,
                            border: Border.all(
                              color: context.paleta.texto.withOpacity(0.08),
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.email_outlined,
                                color: context.paleta.deshabilitado,
                                size: 16,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  widget.correo,
                                  style: TextStyle(
                                    color: context.paleta.deshabilitado,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.lock,
                                color: context.paleta.deshabilitado,
                                size: 13,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'El correo institucional no se puede modificar',
                          style: TextStyle(
                            color: context.paleta.deshabilitado,
                            fontSize: 9,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _campo(
                          etiqueta: 'PLACA DE MOTOCICLETA',
                          icono: Icons.two_wheeler,
                          controller: placaController,
                          hint: 'Ej. ABC-12D',
                          formateadores: PlacaMoto.formateadores,
                          capitalizacion: TextCapitalization.characters,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Escríbela tal como aparece en tu moto',
                          style: TextStyle(
                            color: context.paleta.textoTenue,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _campo(
                          etiqueta: 'MARCA DE LA MOTO',
                          icono: Icons.sell_outlined,
                          controller: marcaController,
                          hint: 'Ej. Yamaha',
                          capitalizacion: TextCapitalization.words,
                          formateadores: DatosMoto.formateadores,
                        ),
                        const SizedBox(height: 12),
                        _campo(
                          etiqueta: 'COLOR DE LA MOTO',
                          icono: Icons.palette_outlined,
                          controller: colorController,
                          hint: 'Ej. Negro',
                          capitalizacion: TextCapitalization.words,
                          formateadores: DatosMoto.formateadores,
                        ),
                        const SizedBox(height: 24),
                        // Botón Guardar
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _guardar,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: context.paleta.primario,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: context.paleta.sobrePrimario,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.save,
                                        color: context.paleta.sobrePrimario,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Guardar cambios',
                                        style: TextStyle(
                                          color: context.paleta.sobrePrimario,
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
