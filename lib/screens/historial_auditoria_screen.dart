import 'package:flutter/material.dart';
import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../models/usuario.dart';
import '../services/auditoria_service.dart';
import '../services/usuario_service.dart';
import '../theme/paleta.dart';

/// Historial de auditoría (solo `super_admin`): quién, cuándo, qué y por qué.
class HistorialAuditoriaScreen extends StatelessWidget {
  const HistorialAuditoriaScreen({super.key});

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

  static (IconData, Color) _icono(
    BuildContext context,
    AccionAuditoria accion,
  ) => switch (accion) {
    AccionAuditoria.forzarEstado => (Icons.swap_horiz, context.paleta.aviso),
    AccionAuditoria.crearEspacio => (
      Icons.add_circle_outline,
      context.paleta.exito,
    ),
    AccionAuditoria.eliminarEspacio => (
      Icons.delete_outline,
      context.paleta.error,
    ),
    AccionAuditoria.inhabilitarEspacio => (
      Icons.do_not_disturb_on_outlined,
      context.paleta.errorTexto,
    ),
    AccionAuditoria.habilitarEspacio => (
      Icons.check_circle_outline,
      context.paleta.exito,
    ),
    AccionAuditoria.suspenderCuenta => (Icons.block, context.paleta.errorTexto),
    AccionAuditoria.revocarSuspension => (
      Icons.lock_open,
      context.paleta.exito,
    ),
    AccionAuditoria.cambiarDuracion => (
      Icons.timer_outlined,
      context.paleta.morado,
    ),
    AccionAuditoria.cambiarHorario => (Icons.schedule, context.paleta.morado),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.paleta.fondo,
      body: StreamBuilder<List<Usuario>>(
        // Para mostrar el nombre de quien hizo cada acción.
        stream: UsuarioService().escucharUsuarios(),
        builder: (context, usuariosSnap) {
          final nombres = {
            for (final u in usuariosSnap.data ?? <Usuario>[])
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
                    style: TextStyle(color: context.paleta.primarioClaro),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return Center(
                  child: CircularProgressIndicator(
                    color: context.paleta.primario,
                  ),
                );
              }
              final registros = snapshot.data!;
              if (registros.isEmpty) {
                return Center(
                  child: Text(
                    'Todavía no hay acciones registradas.',
                    style: TextStyle(color: context.paleta.primarioClaro),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: registros.length,
                itemBuilder: (context, i) {
                  final r = registros[i];
                  final (icono, color) = _icono(context, r.accion);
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
                      color: context.paleta.destacada,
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
                                style: TextStyle(
                                  color: context.paleta.texto,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '"${r.motivo}"',
                                style: TextStyle(
                                  color: context.paleta.textoSecundario,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${nombres[r.superAdminId] ?? r.superAdminId} · '
                                '${_fecha(r.fecha)}'
                                '${r.reservaId != null ? ' · Reserva ${r.reservaId}' : ''}',
                                style: TextStyle(
                                  color: context.paleta.primarioClaro,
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
