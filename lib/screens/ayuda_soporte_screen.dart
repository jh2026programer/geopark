import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_info.dart';
import '../config/documentos.dart';
import '../services/configuracion_service.dart';
import '../widgets/boton_volver.dart';
import '../widgets/seccion.dart';
import 'documento_screen.dart';
import 'ruta_screen.dart';

class AyudaSoporteScreen extends StatelessWidget {
  const AyudaSoporteScreen({super.key});

  static const _azul = Color(0xFF5B9BD5);
  static const _verde = Color(0xFF22C55E);
  static const _naranja = Color(0xFFFB923C);
  static const _morado = Color(0xFFA78BFA);

  void _abrirDocumento(BuildContext context, Documento documento) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DocumentoScreen(documento: documento)),
    );
  }

  Future<void> _abrirUrl(BuildContext context, Uri uri) async {
    final mensajero = ScaffoldMessenger.of(context);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      mensajero.showSnackBar(
        const SnackBar(content: Text('No se pudo abrir la aplicación')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutos = ConfiguracionService.duracionReserva.inMinutes;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFF0D1B3E),
            child: const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BotonVolver(color: Color(0xFF4A7FA5)),
                    SizedBox(height: 6),
                    Text(
                      'Ayuda y soporte',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Guía, preguntas frecuentes y contacto',
                      style: TextStyle(color: Color(0xFF6B8FB5), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
              children: [
                // Resumen de la regla principal, con la duración vigente.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF132952),
                    border: Border.all(
                      color: const Color(0xFF2171E5).withOpacity(0.25),
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, color: _azul, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Al reservar tienes $minutos minutos para llegar y '
                          'validar tu código QR en la entrada del parqueadero.',
                          style: const TextStyle(
                            color: Color(0xFFD5E3F2),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.menu_book_outlined,
                  titulo: 'Empieza aquí',
                  color: _azul,
                  children: [
                    ItemSeccion(
                      icono: Icons.route_outlined,
                      titulo: 'Guía de uso',
                      subtitulo:
                          'Paso a paso: reservar, llegar, entrar y salir',
                      color: _azul,
                      alPulsar: () =>
                          _abrirDocumento(context, Documentos.guia(minutos)),
                    ),
                    ItemSeccion(
                      icono: Icons.map_outlined,
                      titulo: 'Cómo llegar al parqueadero',
                      subtitulo:
                          'Entrada de motos · ${AppInfo.sede} (usa tu ubicación)',
                      color: _verde,
                      alPulsar: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RutaScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.help_outline,
                  titulo: 'Preguntas frecuentes',
                  color: _naranja,
                  children: [
                    for (final (pregunta, respuesta) in Documentos.preguntas(
                      minutos,
                    ))
                      PreguntaFrecuente(
                        pregunta: pregunta,
                        respuesta: respuesta,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.support_agent,
                  titulo: 'Contacto',
                  color: _verde,
                  children: [
                    const ItemSeccion(
                      icono: Icons.local_parking,
                      titulo: 'En el parqueadero',
                      subtitulo:
                          'El personal de la entrada puede ayudarte con tu '
                          'reserva, la entrada o la salida.',
                      color: _verde,
                    ),
                    if (AppInfo.hayCorreoSoporte)
                      ItemSeccion(
                        icono: Icons.mail_outline,
                        titulo: 'Correo de soporte',
                        subtitulo: AppInfo.correoSoporte,
                        color: _azul,
                        alPulsar: () => _abrirUrl(
                          context,
                          Uri(
                            scheme: 'mailto',
                            path: AppInfo.correoSoporte,
                            query: 'subject=Ayuda con GeoPark',
                          ),
                        ),
                      ),
                    if (AppInfo.hayTelefonoSoporte)
                      ItemSeccion(
                        icono: Icons.phone_outlined,
                        titulo: 'Teléfono',
                        subtitulo: AppInfo.telefonoSoporte,
                        color: _azul,
                        alPulsar: () => _abrirUrl(
                          context,
                          Uri(scheme: 'tel', path: AppInfo.telefonoSoporte),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.description_outlined,
                  titulo: 'Documentos',
                  color: _morado,
                  children: [
                    ItemSeccion(
                      icono: Icons.gavel_outlined,
                      titulo: 'Términos y condiciones',
                      subtitulo: 'Reglas de uso de GeoPark',
                      color: _morado,
                      alPulsar: () =>
                          _abrirDocumento(context, Documentos.terminos),
                    ),
                    ItemSeccion(
                      icono: Icons.privacy_tip_outlined,
                      titulo: 'Política de privacidad',
                      subtitulo: 'Qué datos usamos y para qué',
                      color: _morado,
                      alPulsar: () =>
                          _abrirDocumento(context, Documentos.privacidad),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  '${AppInfo.nombreApp} · ${AppInfo.institucion} '
                  '(${AppInfo.siglas}) · ${AppInfo.sede}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF4A6A8A), fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
