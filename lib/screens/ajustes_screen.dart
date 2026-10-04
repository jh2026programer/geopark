import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/configuracion_service.dart';
import '../theme/paleta.dart';
import '../widgets/ajuste_horario.dart';

/// Ajustes del parqueadero (solo `super_admin`): la duración de la reserva y
/// el horario, iguales para todos y sin recompilar la app.
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  Color get _azul => context.paleta.primario;
  Color get _textoSuave => context.paleta.primarioClaro;

  final _configuracion = ConfiguracionService();
  final _authService = AuthService();
  late final Stream<int> _duracion = _configuracion.escucharDuracionMin();

  /// Valor que se está editando (`null` = aún no se ha tocado).
  int? _editando;
  bool _guardando = false;

  Future<void> _guardar(int actual, int nuevo) async {
    setState(() => _guardando = true);
    try {
      await _configuracion.guardarDuracion(
        minutos: nuevo,
        anterior: actual,
        superAdminId: _authService.usuarioActual?.uid ?? '',
      );
      if (!mounted) return;
      setState(() => _editando = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Las reservas nuevas durarán $nuevo min'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo guardar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.paleta.fondo,
      body: StreamBuilder<int>(
        stream: _duracion,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'No se pudo leer la configuración.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textoSuave),
              ),
            );
          }
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator(color: _azul));
          }
          final actual = snapshot.data!;
          final valor = _editando ?? actual;
          final cambiado = valor != actual;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.paleta.destacada,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _azul.withOpacity(0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.timer_outlined, color: _azul),
                        const SizedBox(width: 8),
                        Text(
                          'Duración de la reserva',
                          style: TextStyle(
                            color: context.paleta.texto,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tiempo que tiene cada usuario para llegar y validar su '
                      'QR en la entrada. Es igual para todos. El cambio aplica '
                      'a las reservas nuevas; las que ya existen conservan su '
                      'tiempo.',
                      style: TextStyle(color: _textoSuave, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          onPressed:
                              _guardando ||
                                  valor <=
                                      ConfiguracionService.duracionMinimaMin
                              ? null
                              : () => setState(() => _editando = valor - 1),
                          icon: const Icon(Icons.remove),
                        ),
                        const SizedBox(width: 18),
                        Text(
                          '$valor min',
                          style: TextStyle(
                            color: context.paleta.texto,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 18),
                        IconButton.filledTonal(
                          onPressed:
                              _guardando ||
                                  valor >=
                                      ConfiguracionService.duracionMaximaMin
                              ? null
                              : () => setState(() => _editando = valor + 1),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final opcion in [5, 10, 15, 20, 30])
                          ChoiceChip(
                            label: Text('$opcion min'),
                            selected: valor == opcion,
                            onSelected: _guardando
                                ? null
                                : (_) => setState(() => _editando = opcion),
                            selectedColor: _azul,
                            backgroundColor: context.paleta.superficie,
                            labelStyle: TextStyle(
                              color: valor == opcion
                                  ? context.paleta.sobrePrimario
                                  : context.paleta.texto,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            showCheckmark: false,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: !cambiado || _guardando
                            ? null
                            : () => _guardar(actual, valor),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _azul,
                          foregroundColor: context.paleta.sobrePrimario,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _guardando
                              ? 'Guardando…'
                              : cambiado
                              ? 'Guardar ($actual → $valor min)'
                              : 'Sin cambios (actual: $actual min)',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const AjusteHorario(),
            ],
          );
        },
      ),
    );
  }
}
