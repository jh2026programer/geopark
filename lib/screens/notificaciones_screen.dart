import 'package:flutter/material.dart';
import '../theme/paleta.dart';

class NotificacionesScreen extends StatelessWidget {
  final List<Map<String, dynamic>> notificaciones;

  const NotificacionesScreen({super.key, required this.notificaciones});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.paleta.fondo,
      body: Column(
        children: [
          // Topbar
          Container(
            decoration: BoxDecoration(color: context.paleta.cabecera),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notificaciones',
                          style: TextStyle(
                            color: context.paleta.texto,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notificaciones.isEmpty
                              ? 'Sin notificaciones nuevas'
                              : '${notificaciones.length} notificaciones',
                          style: TextStyle(
                            color: context.paleta.textoTenue,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: context.paleta.texto.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.close,
                          color: context.paleta.textoAtenuado,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Body
          Expanded(
            child: notificaciones.isEmpty
                ? _buildEmptyState(context)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                    itemCount: notificaciones.length,
                    itemBuilder: (context, index) {
                      final n = notificaciones[index];
                      final esConfirmada = n['tipo'] == 'confirmada';

                      return _buildNotificationItem(
                        context,
                        title: n['titulo'],
                        message: n['mensaje'],
                        time: n['tiempo'],
                        isRead: n['leida'] ?? false,
                        isConfirmada: esConfirmada,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: context.paleta.superficie,
              border: Border.all(color: context.paleta.texto.withOpacity(0.06)),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              Icons.notifications_off,
              color: context.paleta.divisor,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Todo tranquilo por aquí',
            style: TextStyle(
              color: context.paleta.texto,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Cuando tengas notificaciones de reservas\no alertas del parqueadero, aparecerán aquí.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.paleta.textoTenue, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(
    BuildContext context, {
    required String title,
    required String message,
    required String time,
    required bool isRead,
    required bool isConfirmada,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.superficie,
        border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isConfirmada
                  ? context.paleta.exito.withOpacity(0.12)
                  : context.paleta.naranja.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isConfirmada ? Icons.check_circle : Icons.warning_amber,
              color: isConfirmada
                  ? context.paleta.exito
                  : context.paleta.naranja,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: context.paleta.texto,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    color: context.paleta.textoTenue,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  time,
                  style: TextStyle(
                    color: context.paleta.deshabilitado,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          if (!isRead)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: context.paleta.primario,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}
