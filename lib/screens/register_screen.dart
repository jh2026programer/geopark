import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/documentos.dart';
import '../utils/correo_institucional.dart';
import '../utils/moto.dart';
import '../utils/nombres.dart';
import '../utils/placa.dart';
import '../widgets/boton_volver.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/usuario_service.dart';
import '../theme/paleta.dart';
import 'documento_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController nombresController = TextEditingController();
  final TextEditingController apellidosController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController placaController = TextEditingController();
  final TextEditingController marcaController = TextEditingController();
  final TextEditingController colorController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _aceptoPolitica = false;
  final _authService = AuthService();
  final _usuarioService = UsuarioService();

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
    );
  }

  void _registrarEnFirebase() async {
    if (nombresController.text.trim().isEmpty ||
        apellidosController.text.trim().isEmpty ||
        emailController.text.trim().isEmpty ||
        placaController.text.trim().isEmpty ||
        marcaController.text.trim().isEmpty ||
        colorController.text.trim().isEmpty ||
        passwordController.text.isEmpty ||
        confirmPasswordController.text.isEmpty) {
      _mostrarError('Por favor completa todos los campos.');
      return;
    }

    final errorNombre =
        NombrePersona.validar(nombresController.text, 'nombres') ??
        NombrePersona.validar(apellidosController.text, 'apellidos');
    if (errorNombre != null) {
      _mostrarError(errorNombre);
      return;
    }

    final errorMoto =
        PlacaMoto.validar(placaController.text) ??
        DatosMoto.validarMarca(marcaController.text) ??
        DatosMoto.validarColor(colorController.text);
    if (errorMoto != null) {
      _mostrarError(errorMoto);
      return;
    }

    // Estudiantes (@uts.edu.co) y docentes (@correo.uts.edu.co) se registran
    // igual; el personal admin lo crea un super_admin desde su panel.
    if (!CorreoInstitucional.esValido(emailController.text)) {
      _mostrarError(CorreoInstitucional.mensajeError);
      return;
    }

    if (passwordController.text != confirmPasswordController.text) {
      _mostrarError('Las contraseñas no coinciden');
      return;
    }

    if (passwordController.text.length < 6) {
      _mostrarError('La contraseña debe tener mínimo 6 caracteres');
      return;
    }

    if (!_aceptoPolitica) {
      _mostrarError(
        'Para crear la cuenta debes aceptar los términos y el tratamiento '
        'de tus datos.',
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final userId = await _authService.registrar(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      final nombres = NombrePersona.normalizar(nombresController.text);
      final apellidos = NombrePersona.normalizar(apellidosController.text);
      await _usuarioService.crearUsuario(
        Usuario(
          id: userId,
          nombre: '$nombres $apellidos',
          nombres: nombres,
          apellidos: apellidos,
          email: emailController.text.trim(),
          placa: PlacaMoto.normalizar(placaController.text),
          marca: DatosMoto.normalizar(marcaController.text),
          color: DatosMoto.normalizar(colorController.text),
          fechaRegistro: DateTime.now(),
          // Todo registro nuevo es estudiante; solo un super_admin puede
          // cambiar el rol desde la app.
          rol: RolUsuario.usuario,
        ),
        aceptoPolitica: true,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Cuenta creada exitosamente'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      String mensaje;
      switch (e.code) {
        case 'email-already-in-use':
          mensaje = 'Este correo ya está registrado';
          break;
        case 'invalid-email':
          mensaje = 'Correo electrónico inválido';
          break;
        case 'weak-password':
          mensaje = 'La contraseña es muy débil (mínimo 6 caracteres)';
          break;
        default:
          mensaje = 'Error: ${e.message}';
      }
      _mostrarError(mensaje);
    } catch (e) {
      _mostrarError('Error al registrar: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.paleta.fondo,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.paleta.fondoDegradado,
              context.paleta.fondo,
              context.paleta.fondo,
            ],
          ),
        ),
        child: Column(
          children: [
            // Espacio para status bar
            const SizedBox(height: 40),

            // Header con botón volver
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [BotonVolver()]),
            ),

            const SizedBox(height: 10),

            // Icono y título
            Center(
              child: Column(
                children: [
                  Container(
                    width: 55,
                    height: 55,
                    decoration: BoxDecoration(
                      color: context.paleta.primario.withOpacity(0.15),
                      border: Border.all(
                        color: context.paleta.primario.withOpacity(0.4),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.person_add,
                      color: context.paleta.primarioClaro,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Crear cuenta',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: context.paleta.texto,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Únete a GeoPark',
                    style: TextStyle(
                      fontSize: 11,
                      color: context.paleta.textoTenue,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Para quién es el registro (en lugar de los pasos 1-2-3).
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: context.paleta.primario.withOpacity(0.08),
                  border: Border.all(
                    color: context.paleta.primario.withOpacity(0.25),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.school_outlined,
                      color: context.paleta.primarioClaro,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Para estudiantes (@uts.edu.co) y docentes '
                        '(@correo.uts.edu.co) de la UTS.',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.paleta.textoSecundario,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Formulario
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildField(
                      label: 'NOMBRES',
                      icon: Icons.person_outline,
                      controller: nombresController,
                      hint: 'Ej. Juan Carlos',
                      capitalizacion: TextCapitalization.words,
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'APELLIDOS',
                      icon: Icons.badge_outlined,
                      controller: apellidosController,
                      hint: 'Ej. Pérez Gómez',
                      capitalizacion: TextCapitalization.words,
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'CORREO INSTITUCIONAL',
                      icon: Icons.email_outlined,
                      controller: emailController,
                      hint: 'usuario@uts.edu.co',
                      teclado: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'PLACA DE MOTOCICLETA',
                      icon: Icons.two_wheeler,
                      controller: placaController,
                      hint: 'Ej. ABC-12D',
                      formateadores: PlacaMoto.formateadores,
                      capitalizacion: TextCapitalization.characters,
                      ayuda: 'Escríbela tal como aparece en tu moto',
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'MARCA DE LA MOTO',
                      icon: Icons.sell_outlined,
                      controller: marcaController,
                      hint: 'Ej. Yamaha',
                      capitalizacion: TextCapitalization.words,
                      formateadores: DatosMoto.formateadores,
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'COLOR DE LA MOTO',
                      icon: Icons.palette_outlined,
                      controller: colorController,
                      hint: 'Ej. Negro',
                      capitalizacion: TextCapitalization.words,
                      formateadores: DatosMoto.formateadores,
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'CONTRASEÑA',
                      icon: Icons.lock_outline,
                      controller: passwordController,
                      hint: 'Mínimo 6 caracteres',
                      obscure: true,
                      showSuffix: true,
                      obscureToggle: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      isObscure: _obscurePassword,
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'CONFIRMAR CONTRASEÑA',
                      icon: Icons.lock_outline,
                      controller: confirmPasswordController,
                      hint: 'Repite tu contraseña',
                      obscure: true,
                      showSuffix: true,
                      obscureToggle: () {
                        setState(() {
                          _obscureConfirmPassword = !_obscureConfirmPassword;
                        });
                      },
                      isObscure: _obscureConfirmPassword,
                    ),
                    const SizedBox(height: 16),
                    _buildAutorizacion(),
                    const SizedBox(height: 20),

                    // Botón crear cuenta
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _registrarEnFirebase,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.paleta.primario,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: isLoading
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
                                    Icons.check,
                                    color: context.paleta.sobrePrimario,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Crear cuenta',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: context.paleta.sobrePrimario,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Enlace para volver al login
                    Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '¿Ya tienes cuenta?',
                            style: TextStyle(
                              color: context.paleta.textoTenue,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Text(
                              'Inicia sesión',
                              style: TextStyle(
                                color: context.paleta.primario,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Autorización del tratamiento de datos, obligatoria para registrarse.
  Widget _buildAutorizacion() {
    Widget enlace(String texto, Documento documento) => GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DocumentoScreen(documento: documento),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          texto,
          style: TextStyle(
            color: context.paleta.primarioClaro,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
            decorationColor: context.paleta.primarioClaro,
          ),
        ),
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: _aceptoPolitica,
          activeColor: context.paleta.primario,
          checkColor: context.paleta.sobrePrimario,
          visualDensity: VisualDensity.compact,
          onChanged: (valor) =>
              setState(() => _aceptoPolitica = valor ?? false),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => setState(() => _aceptoPolitica = !_aceptoPolitica),
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Autorizo el tratamiento de mis datos personales y de mi '
                    'ubicación para usar GeoPark, y acepto los términos de uso.',
                    style: TextStyle(
                      color: context.paleta.textoSecundario,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              Wrap(
                spacing: 16,
                children: [
                  enlace('Términos de uso', Documentos.terminos),
                  enlace('Política de privacidad', Documentos.privacidad),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildField({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    required String hint,
    bool obscure = false,
    bool showSuffix = false,
    VoidCallback? obscureToggle,
    bool isObscure = true,
    TextCapitalization capitalizacion = TextCapitalization.none,
    TextInputType? teclado,
    List<TextInputFormatter>? formateadores,
    String? ayuda,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: context.paleta.textoTenue,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: context.paleta.superficieAlta,
            border: Border.all(color: context.paleta.texto.withOpacity(0.06)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(icon, color: context.paleta.primario, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure && isObscure,
                  textCapitalization: capitalizacion,
                  keyboardType: teclado,
                  inputFormatters: formateadores,
                  style: TextStyle(color: context.paleta.texto, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(
                      color: context.paleta.texto.withOpacity(0.25),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (showSuffix)
                GestureDetector(
                  onTap: obscureToggle,
                  child: Icon(
                    isObscure ? Icons.visibility_off : Icons.visibility,
                    color: context.paleta.texto.withOpacity(0.3),
                    size: 18,
                  ),
                ),
            ],
          ),
        ),
        if (ayuda != null) ...[
          const SizedBox(height: 4),
          Text(
            ayuda,
            style: TextStyle(fontSize: 10, color: context.paleta.textoTenue),
          ),
        ],
      ],
    );
  }
}
