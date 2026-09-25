import 'package:flutter/material.dart';
import '../utils/correo_institucional.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/usuario_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController placaController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  final _authService = AuthService();
  final _usuarioService = UsuarioService();

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
    );
  }

  void _registrarEnFirebase() async {
    if (nameController.text.isEmpty ||
        emailController.text.isEmpty ||
        placaController.text.isEmpty ||
        passwordController.text.isEmpty ||
        confirmPasswordController.text.isEmpty) {
      _mostrarError('Por favor completa todos los campos.');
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

    setState(() => isLoading = true);

    try {
      final userId = await _authService.registrar(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      await _usuarioService.crearUsuario(
        Usuario(
          id: userId,
          nombre: nameController.text.trim(),
          email: emailController.text.trim(),
          placa: placaController.text.trim().toUpperCase(),
          fechaRegistro: DateTime.now(),
          // Todo registro nuevo es estudiante; solo un super_admin puede
          // cambiar el rol desde la app.
          rol: RolUsuario.estudiante,
        ),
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
      backgroundColor: const Color(0xFF0A0A0F),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF060D1E),
              const Color(0xFF0A0A0F),
              const Color(0xFF0A0A0F),
            ],
          ),
        ),
        child: Column(
          children: [
            // Espacio para status bar
            const SizedBox(height: 40),

            // Header con botón volver
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.arrow_back,
                          color: Color(0xFF5B9BD5),
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Volver',
                          style: TextStyle(
                            color: Color(0xFF5B9BD5),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
                      color: const Color(0xFF2171E5).withOpacity(0.15),
                      border: Border.all(
                        color: const Color(0xFF2171E5).withOpacity(0.4),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.person_add,
                      color: Color(0xFF5B9BD5),
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Crear cuenta',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Únete a UTS Parking',
                    style: TextStyle(fontSize: 11, color: Color(0xFF3D6E9E)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Steps (pasos)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _buildStep('1', true, true),
                  Expanded(
                    child: Container(
                      height: 1,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                  _buildStep('2', true, true),
                  Expanded(
                    child: Container(
                      height: 1,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                  _buildStep('3', false, false),
                  const SizedBox(width: 12),
                  const Text(
                    'Paso 2 de 3',
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF3D6E9E),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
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
                      label: 'NOMBRE COMPLETO',
                      icon: Icons.person_outline,
                      controller: nameController,
                      hint: 'Juan Pérez',
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'CORREO INSTITUCIONAL',
                      icon: Icons.email_outlined,
                      controller: emailController,
                      hint: 'usuario@uts.edu.co',
                    ),
                    const SizedBox(height: 14),
                    _buildField(
                      label: 'PLACA DE MOTOCICLETA',
                      icon: Icons.two_wheeler,
                      controller: placaController,
                      hint: 'ABC-123',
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
                    const SizedBox(height: 24),

                    // Botón crear cuenta
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _registrarEnFirebase,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2171E5),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: isLoading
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
                                    Icons.check,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Crear cuenta',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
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
                          const Text(
                            '¿Ya tienes cuenta?',
                            style: TextStyle(
                              color: Color(0xFF3D6E9E),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Text(
                              'Inicia sesión',
                              style: TextStyle(
                                color: Color(0xFF2171E5),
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

  Widget _buildStep(String number, bool isDone, bool isCurrent) {
    if (isDone) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFF2171E5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.check, color: Colors.white, size: 14),
      );
    } else if (isCurrent) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFF2171E5).withOpacity(0.15),
          border: Border.all(color: const Color(0xFF2171E5), width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            number,
            style: const TextStyle(
              color: Color(0xFF5B9BD5),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    } else {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xFF13131F),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            number,
            style: const TextStyle(
              color: Color(0xFF2A2A3D),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }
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
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFF3D6E9E),
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF13131F),
            border: Border.all(color: Colors.white.withOpacity(0.06)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF2171E5), size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure && isObscure,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.25)),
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
                    color: Colors.white.withOpacity(0.3),
                    size: 18,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
