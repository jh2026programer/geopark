import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_info.dart';
import '../config/documentos.dart';
import '../services/configuracion_service.dart';
import '../widgets/boton_volver.dart';
import '../widgets/seccion.dart';
import 'documento_screen.dart';
import 'ruta_screen.dart';
import '../theme/paleta.dart';

class AyudaSoporteScreen extends StatelessWidget {
  const AyudaSoporteScreen({super.key});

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
    final azul = context.paleta.primarioClaro;
    final verde = context.paleta.exito;
    final naranja = context.paleta.naranja;
    final morado = context.paleta.morado;
    final minutos = ConfiguracionService.duracionReserva.inMinutes;

    return Scaffold(
      backgroundColor: context.paleta.fondo,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: context.paleta.cabecera,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BotonVolver(color: context.paleta.textoAtenuado),
                    const SizedBox(height: 6),
                    Text(
                      'Ayuda y soporte',
                      style: TextStyle(
                        color: context.paleta.texto,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Guía, preguntas frecuentes y contacto',
                      style: TextStyle(
                        color: context.paleta.textoAtenuado,
                        fontSize: 11,
                      ),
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
                    color: context.paleta.destacada,
                    border: Border.all(
                      color: context.paleta.primario.withOpacity(0.25),
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.timer_outlined, color: azul, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Al reservar tienes $minutos minutos para llegar y '
                          'validar tu código QR en la entrada del parqueadero.',
                          style: TextStyle(
                            color: context.paleta.textoClaro,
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
                  color: azul,
                  children: [
                    ItemSeccion(
                      icono: Icons.route_outlined,
                      titulo: 'Guía de uso',
                      subtitulo:
                          'Paso a paso: reservar, llegar, entrar y salir',
                      color: azul,
                      alPulsar: () =>
                          _abrirDocumento(context, Documentos.guia(minutos)),
                    ),
                    ItemSeccion(
                      icono: Icons.map_outlined,
                      titulo: 'Cómo llegar al parqueadero',
                      subtitulo:
                          'Entrada de motos · ${AppInfo.sede} (usa tu ubicación)',
                      color: verde,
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
                  color: naranja,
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
                  color: verde,
                  children: [
                    ItemSeccion(
                      icono: Icons.local_parking,
                      titulo: 'En el parqueadero',
                      subtitulo:
                          'El personal de la entrada puede ayudarte con tu '
                          'reserva, la entrada o la salida.',
                      color: verde,
                    ),
                    if (AppInfo.hayCorreoSoporte)
                      ItemSeccion(
                        icono: Icons.mail_outline,
                        titulo: 'Correo de soporte',
                        subtitulo: AppInfo.correoSoporte,
                        color: azul,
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
                        color: azul,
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
                  color: morado,
                  children: [
                    ItemSeccion(
                      icono: Icons.gavel_outlined,
                      titulo: 'Términos y condiciones',
                      subtitulo: 'Reglas de uso de GeoPark',
                      color: morado,
                      alPulsar: () =>
                          _abrirDocumento(context, Documentos.terminos),
                    ),
                    ItemSeccion(
                      icono: Icons.privacy_tip_outlined,
                      titulo: 'Política de privacidad',
                      subtitulo: 'Qué datos usamos y para qué',
                      color: morado,
                      alPulsar: () =>
                          _abrirDocumento(context, Documentos.privacidad),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  '${AppInfo.nombreApp} · ${AppInfo.institucion} '
                  '(${AppInfo.siglas}) · ${AppInfo.sede}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.paleta.textoAtenuado,
                    fontSize: 10.5,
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
