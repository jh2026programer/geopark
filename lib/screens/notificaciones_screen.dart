import 'package:flutter/material.dart';

class NotificacionesScreen extends StatelessWidget {
  final List<Map<String, dynamic>> notificaciones;

  const NotificacionesScreen({super.key, required this.notificaciones});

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
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Notificaciones',
                          style: TextStyle(
                            color: Colors.white,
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
                          style: const TextStyle(
                            color: Color(0xFF3D6E9E),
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
                          color: Colors.white.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Color(0xFF4A7FA5),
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
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                    itemCount: notificaciones.length,
                    itemBuilder: (context, index) {
                      final n = notificaciones[index];
                      final esConfirmada = n['tipo'] == 'confirmada';

                      return _buildNotificationItem(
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A2A),
              border: Border.all(color: Colors.white.withOpacity(0.06)),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.notifications_off,
              color: Color(0xFF2A2A3D),
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Todo tranquilo por aquí',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Cuando tengas notificaciones de reservas\no alertas del parqueadero, aparecerán aquí.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem({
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
        color: const Color(0xFF1A1A2A),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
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
                  ? const Color(0xFF22C55E).withOpacity(0.12)
                  : const Color(0xFFFB923C).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isConfirmada ? Icons.check_circle : Icons.warning_amber,
              color: isConfirmada
                  ? const Color(0xFF22C55E)
                  : const Color(0xFFFB923C),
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
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF3D6E9E),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  time,
                  style: const TextStyle(color: Color(0xFF2A3A50), fontSize: 9),
                ),
              ],
            ),
          ),
          if (!isRead)
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFF2171E5),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}
