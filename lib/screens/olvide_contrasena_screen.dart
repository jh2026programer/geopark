import 'package:flutter/material.dart';
import '../utils/correo_institucional.dart';
import '../services/auth_service.dart';
import '../widgets/boton_volver.dart';
import '../theme/paleta.dart';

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

    if (!CorreoInstitucional.esValido(email)) {
      _mostrarMensaje(CorreoInstitucional.mensajeError, isError: true);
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
            backgroundColor: context.paleta.superficieAlta,
            title: const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 50,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Enlace enviado',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.texto,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Revisa tu correo $email',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.paleta.textoSecundario),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sigue las instrucciones para recuperar tu contraseña',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.paleta.textoTenue,
                  ),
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
                child: Text(
                  'Entendido',
                  style: TextStyle(color: context.paleta.primario),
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
      backgroundColor: context.paleta.fondo,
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
                const Align(
                  alignment: Alignment.centerLeft,
                  child: BotonVolver(texto: 'Volver al login'),
                ),

                const SizedBox(height: 20),

                // Icono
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
                    Icons.lock_outline,
                    color: context.paleta.primarioClaro,
                    size: 28,
                  ),
                ),

                const SizedBox(height: 16),

                // Título
                Text(
                  '¿Olvidaste tu contraseña?',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: context.paleta.texto,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Te enviaremos un enlace a tu correo UTS',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.paleta.textoTenue,
                  ),
                ),

                const SizedBox(height: 28),

                // Banner informativo
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.paleta.primario.withOpacity(0.08),
                    border: Border.all(
                      color: context.paleta.primario.withOpacity(0.15),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: context.paleta.primarioClaro,
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Recibirás un enlace de recuperación en tu correo institucional de la UTS en minutos.',
                          style: TextStyle(
                            color: context.paleta.textoSecundario,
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
                  hint: 'usuario@uts.edu.co',
                ),

                const SizedBox(height: 28),

                // Botón enviar
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _enviarRecuperacion,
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
                                Icons.send,
                                color: context.paleta.sobrePrimario,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Enviar enlace de recuperación',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: context.paleta.sobrePrimario,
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
                    Text(
                      '¿Recordaste tu contraseña?',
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
            ],
          ),
        ),
      ],
    );
  }
}
