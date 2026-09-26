import 'package:flutter/material.dart';
import '../services/configuracion_service.dart';
import 'package:url_launcher/url_launcher.dart';

class AyudaSoporteScreen extends StatefulWidget {
  const AyudaSoporteScreen({super.key});

  @override
  State<AyudaSoporteScreen> createState() => _AyudaSoporteScreenState();
}

class _AyudaSoporteScreenState extends State<AyudaSoporteScreen> {
  final List<Map<String, dynamic>> preguntas = [
    {
      'pregunta': '¿Cómo reservo un espacio?',
      'respuesta':
          'Ve a "Reservar", selecciona un espacio disponible (azul) y confirma tu reserva. Recibirás un QR de acceso.',
      'abierta': true,
    },
    {
      'pregunta': '¿Cuánto dura mi reserva?',
      'respuesta':
          'Puedes elegir entre 45, 90, 135 o 180 minutos al momento de reservar.',
      'abierta': true,
    },
    {
      'pregunta': '¿Para qué sirve el código QR?',
      'respuesta':
          'Te permite ingresar y salir del parqueadero automáticamente. El administrador lo escaneará para registrar tu entrada y salida.',
      'abierta': false,
    },
    {
      'pregunta': '¿Puedo tener varias reservas activas?',
      'respuesta':
          'No, solo puedes tener una reserva activa a la vez. Debes cancelar o esperar que expire la actual para hacer una nueva.',
      'abierta': false,
    },
  ];

  // ✅ Función para abrir URL
  Future<void> _abrirUrl(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo abrir el enlace'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ✅ Función para mostrar contenido en diálogo
  void _mostrarContenido(String titulo, String contenido) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2A),
        title: Text(
          titulo,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            contenido,
            style: const TextStyle(color: Color(0xFF9AB8D4)),
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cerrar',
              style: TextStyle(color: Color(0xFF2171E5)),
            ),
          ),
        ],
      ),
    );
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
                      'Ayuda y soporte',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Estamos aquí para ayudarte',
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
                  // Sección Contáctanos
                  _buildSection(
                    title: 'Contáctanos',
                    icon: Icons.headset_mic,
                    iconBg: const Color(0xFF2171E5).withOpacity(0.2),
                    iconColor: const Color(0xFF5B9BD5),
                    children: [
                      _buildContactItem(
                        icon: Icons.email_outlined,
                        title: 'Correo',
                        value: 'soporte@uts.edu.co',
                        iconBg: const Color(0xFF2171E5).withOpacity(0.2),
                        iconColor: const Color(0xFF5B9BD5),
                        onTap: () => _abrirUrl('mailto:soporte@uts.edu.co'),
                      ),
                      _buildContactItem(
                        icon: Icons.phone_outlined,
                        title: 'Teléfono',
                        value: '(607) 685 2525',
                        iconBg: const Color(0xFF22C55E).withOpacity(0.12),
                        iconColor: const Color(0xFF22C55E),
                        onTap: () => _abrirUrl('tel:+57685682525'),
                      ),
                      _buildContactItem(
                        icon: Icons.chat_bubble_outline,
                        title: 'Chat vivo',
                        value: '8AM – 5PM',
                        iconBg: const Color(0xFF8B5CF6).withOpacity(0.15),
                        iconColor: const Color(0xFFA78BFA),
                        onTap: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Sección Preguntas frecuentes
                  _buildSection(
                    title: 'Preguntas frecuentes',
                    icon: Icons.help_outline,
                    iconBg: const Color(0xFFFB923C).withOpacity(0.1),
                    iconColor: const Color(0xFFFB923C),
                    children: [
                      ...preguntas.asMap().entries.map((entry) {
                        final index = entry.key;
                        final p = entry.value;
                        return _buildFaqItem(
                          pregunta: p['pregunta'],
                          respuesta: p['respuesta'],
                          isOpen: p['abierta'],
                          onTap: () {
                            setState(() {
                              preguntas[index]['abierta'] =
                                  !preguntas[index]['abierta'];
                            });
                          },
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // ✅ Sección Recursos (AHORA FUNCIONAL)
                  _buildSection(
                    title: 'Recursos',
                    icon: Icons.menu_book_outlined,
                    iconBg: const Color(0xFF2171E5).withOpacity(0.2),
                    iconColor: const Color(0xFF5B9BD5),
                    children: [
                      _buildResourceItem(
                        icon: Icons.menu_book_outlined,
                        title: 'Guía de usuario',
                        subtitle: 'Manual completo de la app',
                        onTap: () {
                          // Opción 1: Abrir URL del PDF (si lo tienes en Firebase Storage)
                          // _abrirUrl('https://tu-firebase-storage/manual.pdf');

                          // Opción 2: Mostrar contenido en diálogo
                          _mostrarContenido(
                            'Guía de usuario',
                            'GeoPark - Manual de Usuario\n\n'
                                '1. Registro: Usa tu correo institucional (@uts.edu.co para estudiantes o @correo.uts.edu.co para docentes)\n'
                                '2. Reserva: Selecciona un espacio disponible y confirma\n'
                                '3. QR: Muéstralo al admin para entrar/salir\n'
                                '4. Historial: Revisa todas tus reservas\n'
                                '5. Perfil: Actualiza tus datos y placa\n\n'
                                'Para más información, contacta a soporte@uts.edu.co',
                          );
                        },
                        iconBg: const Color(0xFF2171E5).withOpacity(0.15),
                        iconColor: const Color(0xFF5B9BD5),
                      ),
                      _buildResourceItem(
                        icon: Icons.description_outlined,
                        title: 'Términos y condiciones',
                        subtitle: 'Condiciones de uso',
                        onTap: () {
                          _mostrarContenido(
                            'Términos y condiciones',
                            'TÉRMINOS Y CONDICIONES DE USO\n\n'
                                '1. Uso de la aplicación: GeoPark es un servicio exclusivo para estudiantes y personal de las Unidades Tecnológicas de Santander.\n\n'
                                '2. Reservas: Cada usuario puede tener solo una reserva activa a la vez. Las reservas expiran después de ${ConfiguracionService.duracionReserva.inMinutes} minutos si no se confirma la entrada.\n\n'
                                '3. Responsabilidad: El usuario es responsable del uso de su cuenta y QR. No compartir con terceros.\n\n'
                                '4. Cancelaciones: Puedes cancelar tu reserva en cualquier momento desde la app.\n\n'
                                '5. Modificaciones: GeoPark se reserva el derecho de modificar estos términos en cualquier momento.',
                          );
                        },
                        iconBg: const Color(0xFF22C55E).withOpacity(0.12),
                        iconColor: const Color(0xFF22C55E),
                      ),
                      _buildResourceItem(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Política de privacidad',
                        subtitle: 'Protección de datos',
                        onTap: () {
                          _mostrarContenido(
                            'Política de privacidad',
                            'POLÍTICA DE PRIVACIDAD\n\n'
                                '1. Datos recopilados: GeoPark recopila tu correo institucional, nombre, placa del vehículo y fotos de perfil.\n\n'
                                '2. Uso de datos: Los datos se utilizan exclusivamente para gestionar reservas y mejorar el servicio.\n\n'
                                '3. Seguridad: Tus datos están protegidos mediante Firebase Authentication y Realtime Database.\n\n'
                                '4. Tus derechos: Puedes solicitar la eliminación de tu cuenta y datos en cualquier momento.\n\n'
                                '5. Contacto: Para consultas de privacidad, escribe a soporte@uts.edu.co',
                          );
                        },
                        iconBg: const Color(0xFFFB923C).withOpacity(0.1),
                        iconColor: const Color(0xFFFB923C),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Tarjeta de ubicación
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF132952),
                      border: Border.all(
                        color: const Color(0xFF2171E5).withOpacity(0.2),
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2171E5).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.location_on,
                            color: Color(0xFF5B9BD5),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: const Text(
                            'Estamos ubicados en el campus Bucaramanga de las Unidades Tecnológicas de Santander',
                            style: TextStyle(
                              color: Color(0xFF9AB8D4),
                              fontSize: 12,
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

  Widget _buildSection({
    required String title,
    required IconData icon,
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
          ...children,
        ],
      ),
    );
  }

  Widget _buildContactItem({
    required IconData icon,
    required String title,
    required String value,
    required Color iconBg,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 16),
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
                  const SizedBox(height: 2),
                  Text(
                    value,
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

  Widget _buildFaqItem({
    required String pregunta,
    required String respuesta,
    required bool isOpen,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    pregunta,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  isOpen ? Icons.expand_less : Icons.expand_more,
                  color: const Color(0xFF2171E5),
                  size: 18,
                ),
              ],
            ),
            if (isOpen) ...[
              const SizedBox(height: 10),
              Text(
                respuesta,
                style: const TextStyle(
                  color: Color(0xFF4A7FA5),
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResourceItem({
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
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 16),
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
                  const SizedBox(height: 2),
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
}
