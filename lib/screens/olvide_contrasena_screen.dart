import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class OlvideContrasenaScreen extends StatefulWidget {
  const OlvideContrasenaScreen({super.key});

  @override
  State<OlvideContrasenaScreen> createState() => _OlvideContrasenaScreenState();
}

class _OlvideContrasenaScreenState extends State<OlvideContrasenaScreen> {
  final TextEditingController emailController = TextEditingController();
  bool isLoading = false;

  void _mostrarMensaje(String mensaje, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _enviarRecuperacion() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      _mostrarMensaje('Ingresa tu correo institucional', isError: true);
      return;
    }

    if (!email.endsWith('@uts.edu.co') &&
        !email.endsWith('@admin.uts.edu.co')) {
      _mostrarMensaje(
        'Usa tu correo institucional (@uts.edu.co)',
        isError: true,
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      await AuthService().enviarCorreoRecuperacion(email);

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF13131F),
            title: const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 50,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enlace enviado',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Revisa tu correo $email',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF9AB8D4)),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sigue las instrucciones para recuperar tu contraseña',
                  style: TextStyle(fontSize: 12, color: Color(0xFF3D6E9E)),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: const Text(
                  'Entendido',
                  style: TextStyle(color: Color(0xFF2171E5)),
                ),
              ),
            ],
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      String mensaje;
      switch (e.code) {
        case 'user-not-found':
          mensaje = 'No existe una cuenta con ese correo';
          break;
        case 'invalid-email':
          mensaje = 'Correo electrónico inválido';
          break;
        default:
          mensaje = e.message ?? 'Error al enviar el enlace';
      }
      _mostrarMensaje(mensaje, isError: true);
    } catch (e) {
      _mostrarMensaje('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      resizeToAvoidBottomInset:
          true, // ✅ Evita overflow cuando aparece el teclado
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(), // ✅ Scroll suave
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Botón volver (alineado a la izquierda)
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back,
                          color: Color(0xFF5B9BD5),
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Volver al login',
                          style: TextStyle(
                            color: Color(0xFF5B9BD5),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Icono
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
                    Icons.lock_outline,
                    color: Color(0xFF5B9BD5),
                    size: 28,
                  ),
                ),

                const SizedBox(height: 16),

                // Título
                const Text(
                  '¿Olvidaste tu contraseña?',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Te enviaremos un enlace a tu correo UTS',
                  style: TextStyle(fontSize: 12, color: Color(0xFF3D6E9E)),
                ),

                const SizedBox(height: 28),

                // Banner informativo
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2171E5).withOpacity(0.08),
                    border: Border.all(
                      color: const Color(0xFF2171E5).withOpacity(0.15),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: Color(0xFF5B9BD5),
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: const Text(
                          'Recibirás un enlace de recuperación en tu correo institucional de la UTS en minutos.',
                          style: TextStyle(
                            color: Color(0xFF9AB8D4),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Campo correo institucional
                _buildField(
                  label: 'Correo institucional',
                  icon: Icons.email_outlined,
                  controller: emailController,
                  hint: 'estudiante@uts.edu.co',
                ),

                const SizedBox(height: 28),

                // Botón enviar
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _enviarRecuperacion,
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
                              Icon(Icons.send, color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Enviar enlace de recuperación',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 30),

                // Enlace para volver al login
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      '¿Recordaste tu contraseña?',
                      style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 12),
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

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    required String hint,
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
            ],
          ),
        ),
      ],
    );
  }
}
