import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/usuario_service.dart';
import 'register_screen.dart';
import 'home_screen.dart';
import 'admin_home_screen.dart';
import 'olvide_contrasena_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool isLoading = false;
  bool _obscurePassword = true;
  final _authService = AuthService();
  final _usuarioService = UsuarioService();

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
    );
  }

  void _cerrarSesion() async {
    try {
      final user = _authService.usuarioActual;
      if (user != null) {
        await _usuarioService.limpiarDispositivo(user.uid);
      }
      await _authService.cerrarSesion();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const AuthScreen()),
        );
      }
    } catch (e) {
      await _authService.cerrarSesion();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const AuthScreen()),
        );
      }
    }
  }

  void _login() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _mostrarError('Completa todos los campos');
      return;
    }

    if (!email.endsWith('@uts.edu.co') &&
        !email.endsWith('@admin.uts.edu.co')) {
      _mostrarError('Usa tu correo institucional (@uts.edu.co)');
      return;
    }

    setState(() => isLoading = true);

    try {
      final user = await _authService.iniciarSesion(email, password);
      var esAdmin = false;
      if (user != null) {
        await _usuarioService.registrarAcceso(user.uid);
        // Misma regla que main.dart: por rol en la BD, no por el correo.
        esAdmin = await _usuarioService.tieneAccesoAdmin(user.uid);
      }

      if (!mounted) return;

      if (esAdmin) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => AdminHomePage(onCerrarSesion: _cerrarSesion),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => MyHomePage(
              onCerrarSesion: _cerrarSesion,
              userId: user?.uid ?? '',
              email: user?.email ?? email,
            ),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      String mensaje;
      switch (e.code) {
        case 'user-not-found':
          mensaje = 'Usuario no encontrado';
          break;
        case 'wrong-password':
          mensaje = 'Contraseña incorrecta';
          break;
        case 'invalid-email':
          mensaje = 'Correo electrónico inválido';
          break;
        default:
          mensaje = e.message ?? 'Error al iniciar sesión';
      }
      _mostrarError(mensaje);
    } catch (e) {
      _mostrarError('Error: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _irARegistro() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
  }

  void _irARecuperarContrasena() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OlvideContrasenaScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Calcular altura disponible
    final screenHeight = MediaQuery.of(context).size.height;
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: keyboardOpen
                  ? const BouncingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      // Hero Section (se reduce cuando el teclado está abierto)
                      Expanded(
                        flex: keyboardOpen ? 1 : 2,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Color(0xFF060D1E),
                          ),
                          child: Stack(
                            children: [
                              // Círculo 1
                              Positioned(
                                top: -80,
                                left: -60,
                                child: Container(
                                  width: 260,
                                  height: 260,
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0D2D6E,
                                    ).withOpacity(0.6),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              // Círculo 2
                              Positioned(
                                top: 30,
                                right: -80,
                                child: Container(
                                  width: 200,
                                  height: 200,
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF1A4FA0,
                                    ).withOpacity(0.35),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              // Círculo 3
                              Positioned(
                                bottom: -60,
                                left: 40,
                                child: Container(
                                  width: 160,
                                  height: 160,
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0A1F55,
                                    ).withOpacity(0.5),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              // Grid
                              Positioned.fill(
                                child: Opacity(
                                  opacity: 0.06,
                                  child: CustomPaint(
                                    painter: GridPatternPainter(),
                                  ),
                                ),
                              ),
                              // Fade inferior
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: 80,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        const Color(0xFF0A0A0F),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Contenido centrado
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // Logo
                                    Container(
                                      width: 64,
                                      height: 64,
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF2171E5,
                                        ).withOpacity(0.2),
                                        border: Border.all(
                                          color: const Color(
                                            0xFF2171E5,
                                          ).withOpacity(0.4),
                                          width: 1.5,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Icon(
                                        Icons.directions_car,
                                        color: Colors.white,
                                        size: 36,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'UTS Parking',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const Text(
                                      'SISTEMA AUTOMATIZADO',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Color(0xFF3D6E9E),
                                        letterSpacing: 2.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    // Chips
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _buildChip(
                                          Icons.shield_outlined,
                                          'Seguro',
                                        ),
                                        const SizedBox(width: 6),
                                        _buildChip(
                                          Icons.fiber_manual_record,
                                          'En vivo',
                                        ),
                                        const SizedBox(width: 6),
                                        _buildChip(
                                          Icons.location_on_outlined,
                                          'UTS Bucaramanga',
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Formulario (se mantiene fijo)
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Título centrado (sin mano)
                            const Text(
                              'Bienvenido',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Inicia sesión con tu correo institucional',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF3D6E9E),
                              ),
                            ),
                            const SizedBox(height: 24),
                            // Campo correo
                            _buildField(
                              label: 'Correo institucional',
                              icon: Icons.email_outlined,
                              controller: emailController,
                              hint: 'estudiante@uts.edu.co',
                            ),
                            const SizedBox(height: 12),
                            // Campo contraseña
                            _buildField(
                              label: 'Contraseña',
                              icon: Icons.lock_outline,
                              controller: passwordController,
                              hint: '••••••••',
                              obscure: true,
                              showSuffix: true,
                              obscureToggle: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                              isObscure: _obscurePassword,
                            ),
                            const SizedBox(height: 4),
                            // Olvidé contraseña
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _irARecuperarContrasena,
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                ),
                                child: const Text(
                                  '¿Olvidaste tu contraseña?',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF2171E5),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Botón login
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _login,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2171E5),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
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
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.login,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Iniciar sesión',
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
                            const SizedBox(height: 12),
                            // Divisor
                            Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    'o',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.white.withOpacity(0.3),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Botón crear cuenta
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: _irARegistro,
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: const Color(
                                      0xFF2171E5,
                                    ).withOpacity(0.35),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.person_add,
                                      color: Color(0xFF5B9BD5),
                                      size: 18,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Crear cuenta nueva',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF5B9BD5),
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
            );
          },
        ),
      ),
    );
  }

  Widget _buildChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF5B9BD5), size: 10),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF9AB8D4),
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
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

// Painter para el grid del fondo
class GridPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    for (double i = 0; i < size.width; i += 22) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double i = 0; i < size.height; i += 22) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
