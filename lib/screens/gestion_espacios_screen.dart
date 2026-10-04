import 'package:flutter/material.dart';
import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../services/auditoria_service.dart';
import '../services/auth_service.dart';
import '../services/espacio_service.dart';
import '../theme/paleta.dart';

/// CRUD de espacios y override de estado, solo para `super_admin`. Toda
/// acción pide un motivo y queda en el historial de auditoría.
class GestionEspaciosScreen extends StatefulWidget {
  const GestionEspaciosScreen({super.key});

  @override
  State<GestionEspaciosScreen> createState() => _GestionEspaciosScreenState();
}

class _GestionEspaciosScreenState extends State<GestionEspaciosScreen> {
  Color get _fondo => context.paleta.fondo;
  Color get _tarjeta => context.paleta.destacada;
  Color get _azul => context.paleta.primario;
  Color get _amarillo => context.paleta.aviso;
  Color get _gris => context.paleta.gris;
  Color get _rojo => context.paleta.error;
  Color get _textoSuave => context.paleta.primarioClaro;

  final _espacioService = EspacioService();
  final _auditoriaService = AuditoriaService();
  final _authService = AuthService();

  late final Stream<List<Espacio>> _espacios = _espacioService
      .escucharEspacios();
  int? _sotanoFiltro;
  String _busqueda = '';

  String get _miUid => _authService.usuarioActual?.uid ?? '';

  Color get _fueraColor => context.paleta.errorTexto;

  /// Color y texto de un espacio: "Fuera de servicio" tiene prioridad.
  (Color, String) _estiloDe(Espacio e) => e.fueraDeServicio
      ? (_fueraColor, 'Fuera de servicio')
      : _estilo(e.estado);

  (Color, String) _estilo(EstadoEspacio estado) => switch (estado) {
    EstadoEspacio.disponible => (_azul, 'Disponible'),
    EstadoEspacio.reservado => (_amarillo, 'Reservado'),
    EstadoEspacio.ocupado => (_gris, 'Ocupado'),
  };

  void _mensaje(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  /// Diálogo que exige un motivo. Devuelve `null` si se cancela.
  Future<String?> _pedirMotivo({
    required String titulo,
    required String descripcion,
    required String textoBoton,
    Color? colorBoton,
  }) {
    colorBoton ??= _azul;
    final controlador = TextEditingController();
    String? error;
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: context.paleta.superficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            titulo,
            style: TextStyle(
              color: context.paleta.texto,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                descripcion,
                style: TextStyle(
                  color: context.paleta.textoSecundario,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controlador,
                maxLines: 2,
                style: TextStyle(color: context.paleta.texto, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Escribe el motivo',
                  hintStyle: TextStyle(
                    color: context.paleta.textoTenue,
                    fontSize: 12,
                  ),
                  errorText: error,
                  filled: true,
                  fillColor: context.paleta.superficieAlta,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancelar',
                style: TextStyle(color: context.paleta.textoTenue),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: colorBoton),
              onPressed: () {
                final motivo = controlador.text.trim();
                if (motivo.length < 5) {
                  setDialogState(
                    () => error = 'Escribe un motivo (mínimo 5 caracteres)',
                  );
                  return;
                }
                Navigator.pop(context, motivo);
              },
              child: Text(
                textoBoton,
                style: TextStyle(color: context.paleta.sobrePrimario),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Acciones ------------------------------------------------------------

  Future<void> _forzarEstado(Espacio espacio, EstadoEspacio nuevo) async {
    final liberar = nuevo == EstadoEspacio.disponible;
    final motivo = await _pedirMotivo(
      titulo: liberar
          ? 'Liberar ${espacio.codigo}'
          : 'Marcar ${espacio.codigo} ocupado',
      descripcion: liberar
          ? (espacio.estado == EstadoEspacio.disponible
                ? 'El espacio quedará disponible.'
                : 'El espacio quedará disponible. Si tiene una reserva activa '
                      'o en curso, se cancelará como "cancelada por '
                      'administración".')
          : 'Úsalo cuando una moto ocupa el espacio sin reserva. Para '
                'liberarlo después, usa "Liberar".',
      textoBoton: liberar ? 'Liberar' : 'Marcar ocupado',
      colorBoton: liberar ? _azul : _gris,
    );
    if (motivo == null) return;
    try {
      await _auditoriaService.forzarEstado(
        espacio: espacio,
        nuevoEstado: nuevo,
        motivo: motivo,
        superAdminId: _miUid,
      );
      _mensaje('✅ ${espacio.codigo}: ${_estilo(nuevo).$2.toLowerCase()}');
    } catch (e) {
      _mensaje('No se pudo cambiar el estado: $e', error: true);
    }
  }

  Future<void> _inhabilitar(Espacio espacio) async {
    final reservado = espacio.estado == EstadoEspacio.reservado;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.paleta.superficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Poner ${espacio.codigo} fuera de servicio',
          style: TextStyle(
            color: context.paleta.texto,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Nadie podrá reservarlo y no contará en la capacidad hasta que lo '
          'habilites de nuevo.'
          '${reservado ? '\n\nTiene una reserva: se cancelará y el usuario '
                    'recibirá el aviso "cancelada por administración".' : ''}',
          style: TextStyle(color: context.paleta.textoSecundario),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancelar',
              style: TextStyle(color: context.paleta.textoTenue),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _rojo),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Inhabilitar',
              style: TextStyle(color: context.paleta.sobrePrimario),
            ),
          ),
        ],
      ),
    );
    if (confirmado != true) return;
    try {
      await _auditoriaService.inhabilitar(
        espacioId: espacio.id,
        superAdminId: _miUid,
      );
      _mensaje('⛔ ${espacio.codigo} fuera de servicio');
    } on EspacioOcupadoException catch (e) {
      _mensaje(e.toString(), error: true);
    } catch (e) {
      _mensaje('No se pudo inhabilitar: $e', error: true);
    }
  }

  Future<void> _habilitar(Espacio espacio) async {
    try {
      await _auditoriaService.habilitar(
        espacioId: espacio.id,
        superAdminId: _miUid,
      );
      _mensaje('✅ ${espacio.codigo} habilitado de nuevo');
    } catch (e) {
      _mensaje('No se pudo habilitar: $e', error: true);
    }
  }

  void _opciones(Espacio espacio) {
    final disponible = espacio.estado == EstadoEspacio.disponible;
    final ocupado = espacio.estado == EstadoEspacio.ocupado;
    final fuera = espacio.fueraDeServicio;
    showModalBottomSheet(
      context: context,
      backgroundColor: context.paleta.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text(
                'Espacio ${espacio.codigo} · ${_estiloDe(espacio).$2}',
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (espacio.reservaId != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Text(
                  'Reserva ${espacio.reservaId}',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
                ),
              ),
            if (!disponible)
              ListTile(
                leading: Icon(Icons.lock_open, color: _azul),
                title: Text(
                  'Liberar (forzar disponible)',
                  style: TextStyle(color: context.paleta.texto),
                ),
                subtitle: Text(
                  'Para un espacio bloqueado por error. Cancela su reserva.',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _forzarEstado(espacio, EstadoEspacio.disponible);
                },
              ),
            if (disponible && !fuera)
              ListTile(
                leading: Icon(Icons.two_wheeler, color: _gris),
                title: Text(
                  'Marcar ocupado',
                  style: TextStyle(color: context.paleta.texto),
                ),
                subtitle: Text(
                  'Una moto lo ocupa sin reserva.',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _forzarEstado(espacio, EstadoEspacio.ocupado);
                },
              ),
            if (fuera)
              ListTile(
                leading: Icon(Icons.check_circle_outline, color: _azul),
                title: Text(
                  'Habilitar de nuevo',
                  style: TextStyle(color: context.paleta.texto),
                ),
                subtitle: Text(
                  'Vuelve a estar disponible para reservar.',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _habilitar(espacio);
                },
              )
            else
              ListTile(
                enabled: !ocupado,
                leading: Icon(
                  Icons.do_not_disturb_on_outlined,
                  color: ocupado ? _gris : _rojo,
                ),
                title: Text(
                  'Poner fuera de servicio',
                  style: TextStyle(
                    color: ocupado ? _gris : context.paleta.texto,
                  ),
                ),
                subtitle: Text(
                  ocupado
                      ? 'Está ocupado: podrás inhabilitarlo cuando salga la '
                            'moto.'
                      : 'Por ejemplo, si está dañado. No se borra: se '
                            'puede habilitar después.',
                  style: TextStyle(color: _textoSuave, fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _inhabilitar(espacio);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _agregar() async {
    final sotanoCtrl = TextEditingController(text: '1');
    final desdeCtrl = TextEditingController();
    final hastaCtrl = TextEditingController();
    String? error;

    final datos = await showDialog<(int, int, int)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: context.paleta.superficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Agregar espacios',
            style: TextStyle(
              color: context.paleta.texto,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _campoNumero(sotanoCtrl, 'Sótano'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _campoNumero(desdeCtrl, 'Desde N.º')),
                  const SizedBox(width: 10),
                  Expanded(child: _campoNumero(hastaCtrl, 'Hasta N.º')),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Para uno solo, deja "Hasta" vacío. Los que ya existan se '
                'omiten.',
                style: TextStyle(
                  color: context.paleta.textoTenue,
                  fontSize: 11,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    color: context.paleta.errorTexto,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancelar',
                style: TextStyle(color: context.paleta.textoTenue),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _azul),
              onPressed: () {
                final sotano = int.tryParse(sotanoCtrl.text.trim());
                final desde = int.tryParse(desdeCtrl.text.trim());
                final hasta = hastaCtrl.text.trim().isEmpty
                    ? desde
                    : int.tryParse(hastaCtrl.text.trim());
                String? problema;
                if (sotano == null || sotano < 1 || sotano > 9) {
                  problema = 'Sótano entre 1 y 9';
                } else if (desde == null || hasta == null) {
                  problema = 'Escribe los números';
                } else if (desde < 1 || hasta > 999 || desde > hasta) {
                  problema = 'Números entre 1 y 999, "Desde" ≤ "Hasta"';
                } else if (hasta - desde >= 200) {
                  problema = 'Máximo 200 espacios por vez';
                }
                if (problema != null) {
                  setDialogState(() => error = problema);
                  return;
                }
                Navigator.pop(context, (sotano!, desde!, hasta!));
              },
              child: Text(
                'Agregar',
                style: TextStyle(color: context.paleta.sobrePrimario),
              ),
            ),
          ],
        ),
      ),
    );
    if (datos == null) return;
    final (sotano, desde, hasta) = datos;

    try {
      final resultado = await _espacioService.crearEspacios(
        sotano: sotano,
        desde: desde,
        hasta: hasta,
      );
      if (resultado.creados.isNotEmpty) {
        final rango = resultado.creados.length == 1
            ? resultado.creados.first
            : '${resultado.creados.first}…${resultado.creados.last}';
        await _auditoriaService.registrar(
          accion: AccionAuditoria.crearEspacio,
          espacioId: rango,
          superAdminId: _miUid,
          motivo:
              'Alta de ${resultado.creados.length} espacio(s) en el sótano '
              '$sotano',
          estadoNuevo: EstadoEspacio.disponible.valor,
        );
      }
      _mensaje(
        '✅ Creados: ${resultado.creados.length}'
        '${resultado.existentes > 0 ? ' · Ya existían: ${resultado.existentes}' : ''}',
      );
    } catch (e) {
      _mensaje('No se pudieron crear: $e', error: true);
    }
  }

  Widget _campoNumero(TextEditingController controlador, String etiqueta) {
    return TextField(
      controller: controlador,
      keyboardType: TextInputType.number,
      style: TextStyle(color: context.paleta.texto, fontSize: 13),
      decoration: InputDecoration(
        isDense: true,
        labelText: etiqueta,
        labelStyle: TextStyle(color: _textoSuave, fontSize: 12),
        filled: true,
        fillColor: context.paleta.superficieAlta,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ---- Pantalla --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fondo,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _agregar,
        backgroundColor: _azul,
        icon: Icon(Icons.add, color: context.paleta.sobrePrimario),
        label: Text(
          'Agregar espacios',
          style: TextStyle(
            color: context.paleta.sobrePrimario,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: StreamBuilder<List<Espacio>>(
        stream: _espacios,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'No se pudieron cargar los espacios.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textoSuave),
              ),
            );
          }
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator(color: _azul));
          }
          final todos = snapshot.data!;
          final sotanos = todos.map((e) => e.sotano).toSet().toList()..sort();
          final busqueda = _busqueda.trim().toUpperCase();
          final visibles = todos.where((e) {
            if (_sotanoFiltro != null && e.sotano != _sotanoFiltro) {
              return false;
            }
            return busqueda.isEmpty ||
                e.numero.toString().contains(busqueda) ||
                e.codigo.contains(busqueda);
          }).toList();
          final enServicio = todos.where((e) => !e.fueraDeServicio);
          int cuantos(EstadoEspacio estado) =>
              enServicio.where((e) => e.estado == estado).length;
          final fueraDeServicio = todos.length - enServicio.length;

          return Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                color: context.paleta.superficieAlta,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${enServicio.length} en servicio · '
                      '${cuantos(EstadoEspacio.disponible)} libres · '
                      '${cuantos(EstadoEspacio.reservado)} reservados · '
                      '${cuantos(EstadoEspacio.ocupado)} ocupados'
                      '${fueraDeServicio > 0 ? ' · $fueraDeServicio fuera de servicio' : ''}',
                      style: TextStyle(color: _textoSuave, fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      keyboardType: TextInputType.number,
                      onChanged: (v) => setState(() => _busqueda = v),
                      style: TextStyle(
                        color: context.paleta.texto,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Buscar por número',
                        hintStyle: TextStyle(
                          color: context.paleta.textoTenue,
                          fontSize: 12,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: _textoSuave,
                          size: 18,
                        ),
                        filled: true,
                        fillColor: context.paleta.superficie,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final sotano in <int?>[null, ...sotanos])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  sotano == null ? 'Todos' : 'Sótano $sotano',
                                ),
                                selected: _sotanoFiltro == sotano,
                                onSelected: (_) =>
                                    setState(() => _sotanoFiltro = sotano),
                                selectedColor: _azul,
                                backgroundColor: context.paleta.superficie,
                                labelStyle: TextStyle(
                                  color: context.paleta.texto,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                                side: BorderSide(
                                  color: _azul.withOpacity(0.35),
                                ),
                                showCheckmark: false,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: visibles.isEmpty
                    ? Center(
                        child: Text(
                          'No hay espacios que coincidan.',
                          style: TextStyle(color: _textoSuave),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
                        itemCount: visibles.length,
                        itemBuilder: (context, i) => _fila(visibles[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _fila(Espacio espacio) {
    final (color, texto) = _estiloDe(espacio);
    return GestureDetector(
      onTap: () => _opciones(espacio),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _tarjeta,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.local_parking, color: color, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Espacio ${espacio.codigo}',
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                border: Border.all(color: color.withOpacity(0.35)),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                texto,
                style: TextStyle(
                  color: color,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.more_vert, color: _textoSuave, size: 18),
          ],
        ),
      ),
    );
  }
}
