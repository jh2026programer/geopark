import 'package:flutter/material.dart';

import '../models/horario.dart';
import '../services/auth_service.dart';
import '../services/configuracion_service.dart';
import '../theme/paleta.dart';

/// Selector de hora del horario. Solo el reloj: el modo de escribir la hora
/// no cabía en pantallas pequeñas o con letra grande (p. ej. Huawei Mate 9)
/// y mostraba un error de diseño. La letra se limita por la misma razón.
Future<TimeOfDay?> mostrarSelectorHora(
  BuildContext context, {
  required String titulo,
  required TimeOfDay inicial,
}) {
  return showTimePicker(
    context: context,
    helpText: titulo,
    initialTime: inicial,
    initialEntryMode: TimePickerEntryMode.dialOnly,
    builder: (context, hijo) {
      final medios = MediaQuery.of(context);
      return MediaQuery(
        data: medios.copyWith(
          textScaler: medios.textScaler.clamp(maxScaleFactor: 1.15),
        ),
        child: hijo!,
      );
    },
  );
}

/// Tarjeta de Ajustes (super_admin) para el horario del parqueadero:
/// apertura, cierre y días. Fuera del horario no se puede reservar.
class AjusteHorario extends StatefulWidget {
  const AjusteHorario({super.key});

  @override
  State<AjusteHorario> createState() => _AjusteHorarioState();
}

class _AjusteHorarioState extends State<AjusteHorario> {
  final _configuracion = ConfiguracionService();
  late final Stream<HorarioParqueadero> _horario = _configuracion
      .escucharHorario();

  /// Lo que se está editando (`null` = sin cambios).
  HorarioParqueadero? _editando;
  bool _guardando = false;

  Future<void> _elegirHora(
    HorarioParqueadero h, {
    required bool apertura,
  }) async {
    final actual = apertura ? h.aperturaMin : h.cierreMin;
    final elegida = await mostrarSelectorHora(
      context,
      titulo: apertura ? 'Hora de apertura' : 'Hora de cierre',
      inicial: TimeOfDay(hour: (actual ~/ 60) % 24, minute: actual % 60),
    );
    if (elegida == null) return;
    final minutos = elegida.hour * 60 + elegida.minute;
    setState(
      () => _editando = HorarioParqueadero(
        aperturaMin: apertura ? minutos : h.aperturaMin,
        // Las 12:00 a. m. como cierre significan "hasta medianoche".
        cierreMin: apertura ? h.cierreMin : (minutos == 0 ? 1440 : minutos),
        dias: h.dias,
      ),
    );
  }

  void _alternarDia(HorarioParqueadero h, int dia) {
    final dias = {...h.dias};
    dias.contains(dia) ? dias.remove(dia) : dias.add(dia);
    setState(
      () => _editando = HorarioParqueadero(
        aperturaMin: h.aperturaMin,
        cierreMin: h.cierreMin,
        dias: dias,
      ),
    );
  }

  Future<void> _guardar(
    HorarioParqueadero actual,
    HorarioParqueadero nuevo,
  ) async {
    setState(() => _guardando = true);
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await _configuracion.guardarHorario(
        nuevo: nuevo,
        anterior: actual,
        superAdminId: AuthService().usuarioActual?.uid ?? '',
      );
      if (!mounted) return;
      setState(() => _editando = null);
      mensajero.showSnackBar(
        SnackBar(
          content: Text('✅ Horario guardado: $nuevo'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      mensajero.showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar el horario. Revisa tu conexión.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return StreamBuilder<HorarioParqueadero>(
      stream: _horario,
      builder: (context, snapshot) {
        final actual = snapshot.data ?? ConfiguracionService.horario;
        final h = _editando ?? actual;
        final cambiado = h != actual;
        final error = !h.esValido
            ? (h.dias.isEmpty
                  ? 'Elige al menos un día.'
                  : 'La hora de cierre debe ser después de la de apertura.')
            : null;

        Widget hora(String etiqueta, int minutos, bool apertura) => Expanded(
          child: InkWell(
            onTap: _guardando ? null : () => _elegirHora(h, apertura: apertura),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: p.superficie,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.borde),
              ),
              child: Column(
                children: [
                  Text(
                    etiqueta,
                    style: TextStyle(color: p.textoTenue, fontSize: 11),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    HorarioParqueadero.hora(minutos),
                    style: TextStyle(
                      color: p.texto,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.destacada,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.primario.withOpacity(0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.schedule, color: p.primario),
                  const SizedBox(width: 8),
                  Text(
                    'Horario del parqueadero',
                    style: TextStyle(
                      color: p.texto,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Fuera de este horario nadie puede iniciar una reserva (lo '
                'impide también el servidor). Se muestra en Inicio y en '
                'Reservar. Hora de Colombia.',
                style: TextStyle(color: p.primarioClaro, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  hora('Abre', h.aperturaMin, true),
                  const SizedBox(width: 10),
                  hora('Cierra', h.cierreMin, false),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Lunes primero.
                  for (final d in [1, 2, 3, 4, 5, 6, 0])
                    Tooltip(
                      message: HorarioParqueadero.nombresDias[d],
                      child: InkWell(
                        onTap: _guardando ? null : () => _alternarDia(h, d),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: h.dias.contains(d)
                                ? p.primario
                                : p.superficie,
                            border: Border.all(
                              color: h.dias.contains(d) ? p.primario : p.borde,
                            ),
                          ),
                          child: Text(
                            HorarioParqueadero.iniciales[d],
                            style: TextStyle(
                              color: h.dias.contains(d)
                                  ? p.sobrePrimario
                                  : p.textoSecundario,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                error ?? '${h.textoDias} · ${h.textoHoras}',
                style: TextStyle(
                  color: error != null ? p.errorTexto : p.textoSecundario,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: !cambiado || _guardando || error != null
                      ? null
                      : () => _guardar(actual, h),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _guardando
                        ? 'Guardando…'
                        : cambiado
                        ? 'Guardar horario'
                        : 'Sin cambios',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
