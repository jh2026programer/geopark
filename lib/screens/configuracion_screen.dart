import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';

class ConfiguracionScreen extends StatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  String idiomaSeleccionado = 'Español';
  final _authService = AuthService();

  // ✅ Función REAL para cambiar contraseña
  Future<void> _cambiarContrasena() async {
    final currentUser = _authService.usuarioActual;
    if (currentUser == null) {
      _mostrarMensaje('No hay usuario autenticado', isError: true);
      return;
    }

    final TextEditingController currentPassController = TextEditingController();
    final TextEditingController nuevaPassController = TextEditingController();
    final TextEditingController confirmPassController = TextEditingController();
    bool isLoading = false;

    // ✅ Variables para mostrar/ocultar contraseñas
    bool _showCurrentPass = false;
    bool _showNewPass = false;
    bool _showConfirmPass = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A2A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Cambiar contraseña',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ✅ Contraseña actual con ojo
                TextField(
                  controller: currentPassController,
                  obscureText: !_showCurrentPass,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Contraseña actual',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showCurrentPass
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Colors.grey.shade500,
                        size: 20,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          _showCurrentPass = !_showCurrentPass;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // ✅ Nueva contraseña con ojo
                TextField(
                  controller: nuevaPassController,
                  obscureText: !_showNewPass,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Nueva contraseña',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showNewPass ? Icons.visibility : Icons.visibility_off,
                        color: Colors.grey.shade500,
                        size: 20,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          _showNewPass = !_showNewPass;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // ✅ Confirmar contraseña con ojo
                TextField(
                  controller: confirmPassController,
                  obscureText: !_showConfirmPass,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Confirmar nueva contraseña',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showConfirmPass
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Colors.grey.shade500,
                        size: 20,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          _showConfirmPass = !_showConfirmPass;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                  ),
                ),
              ],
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
                onPressed: isLoading
                    ? null
                    : () async {
                        final currentPass = currentPassController.text.trim();
                        final nuevaPass = nuevaPassController.text.trim();
                        final confirmPass = confirmPassController.text.trim();

                        if (currentPass.isEmpty ||
                            nuevaPass.isEmpty ||
                            confirmPass.isEmpty) {
                          _mostrarMensaje(
                            'Completa todos los campos',
                            isError: true,
                          );
                          return;
                        }

                        if (nuevaPass.length < 6) {
                          _mostrarMensaje(
                            'La nueva contraseña debe tener mínimo 6 caracteres',
                            isError: true,
                          );
                          return;
                        }

                        if (nuevaPass != confirmPass) {
                          _mostrarMensaje(
                            'Las contraseñas no coinciden',
                            isError: true,
                          );
                          return;
                        }

                        setDialogState(() => isLoading = true);

                        try {
                          await _authService.cambiarContrasena(
                            actual: currentPass,
                            nueva: nuevaPass,
                          );

                          if (mounted) {
                            Navigator.pop(context);
                            _mostrarMensaje(
                              '✅ Contraseña actualizada correctamente',
                              isError: false,
                            );
                          }
                        } on FirebaseAuthException catch (e) {
                          setDialogState(() => isLoading = false);
                          if (e.code == 'wrong-password') {
                            _mostrarMensaje(
                              'Contraseña actual incorrecta',
                              isError: true,
                            );
                          } else if (e.code == 'requires-recent-login') {
                            _mostrarMensaje(
                              'Debes cerrar sesión y volver a iniciar para cambiar la contraseña',
                              isError: true,
                            );
                          } else {
                            _mostrarMensaje(
                              'Error: ${e.message}',
                              isError: true,
                            );
                          }
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          _mostrarMensaje('Error: $e', isError: true);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2171E5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Actualizar'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _mostrarMensaje(String mensaje, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _enviarCorreo() async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'soporte@uts.edu.co',
      query: 'subject=Consulta%20sobre%20ParkingUTS',
    );
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else {
      _mostrarMensaje('No se puede abrir el correo', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Column(
        children: [
          // Topbar
          Container(
            decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Botón volver
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.arrow_back,
                            color: Color(0xFF4A7FA5),
                            size: 14,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Volver',
                            style: TextStyle(
                              color: Color(0xFF4A7FA5),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Configuración',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Personaliza tu experiencia',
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
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
              child: Column(
                children: [
                  // Sección Idioma (solo Español)
                  _buildSection(
                    icon: Icons.language,
                    title: 'Idioma',
                    iconBg: const Color(0xFFFB923C).withOpacity(0.1),
                    iconColor: const Color(0xFFFB923C),
                    children: [
                      Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 0,
                          vertical: 4,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF13131F),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.06),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFB923C).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Icon(
                                Icons.translate,
                                color: Color(0xFFFB923C),
                                size: 14,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Español',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Sección Seguridad (cambiar contraseña funcional)
                  _buildSection(
                    icon: Icons.shield_outlined,
                    title: 'Seguridad y privacidad',
                    iconBg: const Color(0xFF22C55E).withOpacity(0.12),
                    iconColor: const Color(0xFF22C55E),
                    children: [
                      _buildMenuItem(
                        icon: Icons.lock_outline,
                        title: 'Cambiar contraseña',
                        subtitle: 'Actualiza tu acceso',
                        onTap: _cambiarContrasena,
                        iconBg: const Color(0xFF2171E5).withOpacity(0.2),
                        iconColor: const Color(0xFF5B9BD5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Sección Información (relleno)
                  _buildSection(
                    icon: Icons.info_outline,
                    title: 'Información',
                    iconBg: const Color(0xFF2171E5).withOpacity(0.2),
                    iconColor: const Color(0xFF5B9BD5),
                    children: [
                      _buildContactItem(
                        icon: Icons.email_outlined,
                        title: 'Contacto',
                        subtitle: 'soporte@uts.edu.co',
                        onTap: _enviarCorreo,
                        iconBg: const Color(0xFF2171E5).withOpacity(0.2),
                        iconColor: const Color(0xFF5B9BD5),
                      ),
                      _buildInfoItem(
                        icon: Icons.info_outline,
                        title: 'Versión',
                        subtitle: '1.0.0',
                        iconBg: const Color(0xFF22C55E).withOpacity(0.12),
                        iconColor: const Color(0xFF22C55E),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required String title,
    required Color iconBg,
    required Color iconColor,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: iconColor, size: 15),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          // Children
          ...children,
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color iconBg,
    required Color iconColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: iconColor, size: 14),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF3D6E9E),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF2A2A3D), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildContactItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color iconBg,
    required Color iconColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: iconColor, size: 14),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF3D6E9E),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF2A2A3D), size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: iconColor, size: 14),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF3D6E9E),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
