import 'package:flutter/material.dart';
import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../models/usuario.dart';
import '../services/auditoria_service.dart';
import '../services/usuario_service.dart';

/// Historial de auditoría (solo `super_admin`): quién, cuándo, qué y por qué.
class HistorialAuditoriaScreen extends StatelessWidget {
  const HistorialAuditoriaScreen({super.key});

  static const _textoSuave = Color(0xFF5B9BD5);

  static String _estado(int? valor) => switch (valor) {
    null => '—',
    _ => switch (EstadoEspacio.fromValor(valor)) {
      EstadoEspacio.disponible => 'Disponible',
      EstadoEspacio.ocupado => 'Ocupado',
      EstadoEspacio.reservado => 'Reservado',
    },
  };

  static String _fecha(DateTime f) =>
      '${f.day}/${f.month}/${f.year} '
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

  static (IconData, Color) _icono(AccionAuditoria accion) => switch (accion) {
    AccionAuditoria.forzarEstado => (Icons.swap_horiz, Color(0xFFF59E0B)),
    AccionAuditoria.crearEspacio => (
      Icons.add_circle_outline,
      Color(0xFF22C55E),
    ),
    AccionAuditoria.eliminarEspacio => (
      Icons.delete_outline,
      Color(0xFFEF4444),
    ),
    AccionAuditoria.inhabilitarEspacio => (
      Icons.do_not_disturb_on_outlined,
      Color(0xFFF87171),
    ),
    AccionAuditoria.habilitarEspacio => (
      Icons.check_circle_outline,
      Color(0xFF22C55E),
    ),
    AccionAuditoria.suspenderCuenta => (Icons.block, Color(0xFFF87171)),
    AccionAuditoria.revocarSuspension => (Icons.lock_open, Color(0xFF22C55E)),
    AccionAuditoria.cambiarDuracion => (
      Icons.timer_outlined,
      Color(0xFFA78BFA),
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: StreamBuilder<List<Usuario>>(
        // Para mostrar el nombre de quien hizo cada acción.
        stream: UsuarioService().escucharUsuarios(),
        builder: (context, usuariosSnap) {
          final nombres = {
            for (final u in usuariosSnap.data ?? const <Usuario>[])
              u.id: u.nombre.isEmpty ? u.email : u.nombre,
          };
          return StreamBuilder<List<RegistroAuditoria>>(
            stream: AuditoriaService().escucharHistorial(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'No se pudo cargar el historial.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _textoSuave),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF2171E5)),
                );
              }
              final registros = snapshot.data!;
              if (registros.isEmpty) {
                return const Center(
                  child: Text(
                    'Todavía no hay acciones registradas.',
                    style: TextStyle(color: _textoSuave),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: registros.length,
                itemBuilder: (context, i) {
                  final r = registros[i];
                  final (icono, color) = _icono(r.accion);
                  // Sobre qué fue: un espacio, una cuenta o la configuración.
                  final objetivo = r.espacioId.isNotEmpty
                      ? ' · ${r.espacioId}'
                      : r.usuarioId.isNotEmpty
                      ? ' · ${nombres[r.usuarioId] ?? r.usuarioId}'
                      : '';
                  final cambio = r.accion == AccionAuditoria.forzarEstado
                      ? ' · ${_estado(r.estadoAnterior)} → ${_estado(r.estadoNuevo)}'
                      : '';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF132952),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: color.withOpacity(0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icono, color: color, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r.accion.etiqueta}$objetivo$cambio',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '"${r.motivo}"',
                                style: const TextStyle(
                                  color: Color(0xFF9AB8D4),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${nombres[r.superAdminId] ?? r.superAdminId} · '
                                '${_fecha(r.fecha)}'
                                '${r.reservaId != null ? ' · Reserva ${r.reservaId}' : ''}',
                                style: const TextStyle(
                                  color: _textoSuave,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
