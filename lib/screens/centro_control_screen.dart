import 'dart:async';

import 'package:flutter/material.dart';
import '../models/espacio.dart';
import '../models/registro_auditoria.dart';
import '../models/reserva.dart';
import '../models/suspension.dart';
import '../models/usuario.dart';
import '../services/auditoria_service.dart';
import '../services/configuracion_service.dart';
import '../services/espacio_service.dart';
import '../services/reloj_servidor.dart';
import '../services/reserva_service.dart';
import '../services/suspension_service.dart';
import '../services/usuario_service.dart';
import '../theme/paleta.dart';
import '../utils/estado_parqueadero.dart';
import '../utils/reporte.dart';
import '../widgets/selector_tema.dart';

/// Pestañas del panel del super_admin a las que se puede saltar desde aquí.
enum DestinoPanel { operacion, reportes, gestion }

/// Inicio del super_admin: todo lo que pasa en GeoPark, en vivo.
class CentroControlScreen extends StatefulWidget {
  const CentroControlScreen({
    super.key,
    required this.onIrA,
    required this.onCerrarSesion,
    this.fuentes,
  });

  final void Function(DestinoPanel destino) onIrA;
  final VoidCallback onCerrarSesion;

  /// Datos de ejemplo para la vista previa; por defecto, Firebase.
  final FuentesCentroControl? fuentes;

  @override
  State<CentroControlScreen> createState() => _CentroControlScreenState();
}

class _CentroControlScreenState extends State<CentroControlScreen> {
  List<Espacio> _espacios = const [];
  Map<String, Reserva> _reservas = const {};
  List<Usuario> _usuarios = const [];
  Map<String, Suspension> _suspensiones = const {};
  List<RegistroAuditoria> _historial = const [];
  bool _cargando = true;

  final List<StreamSubscription> _suscripciones = [];
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    void escuchar<T>(Stream<T> s, void Function(T) alLlegar) {
      _suscripciones.add(
        s.listen((v) {
          if (mounted) setState(() => alLlegar(v));
        }, onError: (e) => debugPrint('Centro de control: $e')),
      );
    }

    final f = widget.fuentes ?? FuentesCentroControl.firebase();
    escuchar(f.espacios, (v) {
      _espacios = v;
      _cargando = false;
    });
    escuchar(f.reservas, (v) {
      _reservas = {for (final r in v) r.id: r};
    });
    escuchar(f.usuarios, (v) => _usuarios = v);
    escuchar(f.suspensiones, (v) => _suspensiones = v);
    escuchar(f.historial, (v) => _historial = v);
    // Refresca los "hace X min" y las alertas por tiempo.
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    for (final s in _suscripciones) {
      s.cancel();
    }
    _reloj?.cancel();
    super.dispose();
  }

  Map<String, Usuario> get _porId => {for (final u in _usuarios) u.id: u};

  String _nombre(String? uid) {
    if (uid == null || uid.isEmpty) return 'Alguien';
    final u = _porId[uid];
    if (u == null) return 'Cuenta ${uid.substring(0, uid.length.clamp(0, 6))}';
    return u.nombreCorto.isNotEmpty ? u.nombreCorto : u.email;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final ahora = RelojServidor.ahora();
    final estado = EstadoParqueadero(
      espacios: _espacios,
      reservas: _reservas,
      suspensiones: _suspensiones,
      ahora: ahora,
    );
    final hoy = Reporte.calcular(_reservas.values, PeriodoReporte.hoy, ahora);

    return Scaffold(
      backgroundColor: p.fondo,
      // Franja fija detrás de la barra de estado: al desplazar, el contenido
      // no pasa por debajo de la hora y los íconos.
      body: Column(
        children: [
          Container(
            height: MediaQuery.paddingOf(context).top,
            color: p.cabecera,
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _cabecera(p)),
                  if (_cargando)
                    const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                      sliver: SliverList.list(
                        children: [
                          _alertas(p, estado),
                          const SizedBox(height: 12),
                          _ocupacion(p, estado),
                          const SizedBox(height: 12),
                          _hoy(p, hoy),
                          const SizedBox(height: 12),
                          _actividad(p, ahora),
                          const SizedBox(height: 12),
                          _cuentas(p, estado, ahora),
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

  // ---- Cabecera -------------------------------------------------------

  Widget _cabecera(Paleta p) => Container(
    color: p.cabecera,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 8, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SUPER ADMINISTRADOR',
                    style: TextStyle(
                      color: p.textoAtenuado,
                      fontSize: 10,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Centro de control',
                    style: TextStyle(
                      color: p.textoCabecera,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Lo que pasa en GeoPark, en tiempo real',
                    style: TextStyle(color: p.textoAtenuado, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Apariencia',
              icon: Icon(Icons.palette_outlined, color: p.textoCabecera),
              onPressed: () => mostrarSelectorTema(context),
            ),
            IconButton(
              tooltip: 'Cerrar sesión',
              icon: Icon(Icons.logout, color: p.errorTexto),
              onPressed: widget.onCerrarSesion,
            ),
          ],
        ),
      ),
    ),
  );

  // ---- Secciones ---------------------------------------------------------

  Widget _alertas(Paleta p, EstadoParqueadero estado) {
    final alertas = estado.alertas;
    if (alertas.isEmpty) {
      return _tarjeta(
        p,
        borde: p.exito,
        child: Row(
          children: [
            Icon(Icons.verified_outlined, color: p.exito),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Todo en orden: no hay espacios bloqueados ni reservas '
                'pendientes de liberar.',
                style: TextStyle(color: p.texto, fontSize: 12.5),
              ),
            ),
          ],
        ),
      );
    }
    return _tarjeta(
      p,
      titulo: 'Para revisar',
      icono: Icons.notifications_active_outlined,
      color: p.aviso,
      child: Column(
        children: [
          for (final a in alertas)
            InkWell(
              onTap: () => widget.onIrA(DestinoPanel.gestion),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      a.gravedad == GravedadAlerta.atencion
                          ? Icons.error_outline
                          : Icons.info_outline,
                      size: 18,
                      color: a.gravedad == GravedadAlerta.atencion
                          ? p.errorTexto
                          : p.primarioClaro,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.titulo,
                            style: TextStyle(
                              color: p.texto,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            a.detalle,
                            style: TextStyle(
                              color: p.textoSecundario,
                              fontSize: 11.5,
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

  Widget _ocupacion(Paleta p, EstadoParqueadero estado) {
    final sotanos = estado.porSotano;
    int suma(int Function(OcupacionSotano) f) =>
        sotanos.fold(0, (a, s) => a + f(s));
    return _tarjeta(
      p,
      titulo: 'Ocupación ahora',
      icono: Icons.local_parking,
      color: p.primarioClaro,
      accion: ('Operación', () => widget.onIrA(DestinoPanel.operacion)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _cifra(p, suma((s) => s.disponibles), 'Libres', p.exito),
              _cifra(p, suma((s) => s.reservados), 'Reservados', p.aviso),
              _cifra(p, suma((s) => s.ocupados), 'Ocupados', p.primario),
              _cifra(p, suma((s) => s.fueraDeServicio), 'Fuera serv.', p.gris),
            ],
          ),
          const SizedBox(height: 12),
          for (final s in sotanos) ...[
            Text(
              'Sótano ${s.sotano} · ${s.capacidad} espacios',
              style: TextStyle(
                color: p.textoSecundario,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            _barraApilada(p, s),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _barraApilada(Paleta p, OcupacionSotano s) {
    final total = s.capacidad + s.fueraDeServicio;
    if (total == 0) return const SizedBox.shrink();
    Widget tramo(int n, Color c) => n == 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: n,
            child: Container(color: c),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: Row(
          children: [
            tramo(s.ocupados, p.primario),
            tramo(s.reservados, p.aviso),
            tramo(s.disponibles, p.exito.withOpacity(0.35)),
            tramo(s.fueraDeServicio, p.gris.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  Widget _hoy(Paleta p, Reporte hoy) => _tarjeta(
    p,
    titulo: 'Hoy',
    icono: Icons.today_outlined,
    color: p.primarioClaro,
    accion: ('Reportes', () => widget.onIrA(DestinoPanel.reportes)),
    child: Row(
      children: [
        _cifra(p, hoy.total, 'Reservas', p.primario),
        _cifra(p, hoy.completadas, 'Completadas', p.exito),
        _cifra(p, hoy.vencidas, 'Vencidas', p.errorTexto),
        _cifra(p, hoy.canceladas, 'Canceladas', p.aviso),
      ],
    ),
  );

  Widget _actividad(Paleta p, DateTime ahora) {
    final eventos = _eventos()..sort((a, b) => b.cuando.compareTo(a.cuando));
    final recientes = eventos.take(8).toList();
    final admin = _historial.take(3).toList();
    return _tarjeta(
      p,
      titulo: 'Actividad reciente',
      icono: Icons.timeline,
      color: p.primarioClaro,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (recientes.isEmpty)
            Text(
              'Aún no hay movimiento.',
              style: TextStyle(color: p.textoTenue, fontSize: 12),
            ),
          for (final e in recientes) _filaEvento(p, e, ahora),
          if (admin.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(color: p.divisor, height: 1),
            const SizedBox(height: 8),
            Text(
              'Acciones administrativas',
              style: TextStyle(
                color: p.textoSecundario,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            for (final r in admin)
              _filaEvento(
                p,
                _Evento(
                  r.fecha,
                  Icons.admin_panel_settings_outlined,
                  p.morado,
                  '${_nombre(r.superAdminId)}: ${r.accion.etiqueta.toLowerCase()}'
                  '${r.espacioId.isNotEmpty ? ' (${r.espacioId})' : ''}'
                  '${r.usuarioId.isNotEmpty ? ' · ${_nombre(r.usuarioId)}' : ''}',
                ),
                ahora,
              ),
          ],
        ],
      ),
    );
  }

  List<_Evento> _eventos() {
    final p = context.paleta;
    final eventos = <_Evento>[];
    for (final r in _reservas.values) {
      final quien = _nombre(r.usuarioId);
      final esp = r.codigoEspacio;
      eventos.add(
        _Evento(
          r.fechaReserva,
          Icons.bookmark_add_outlined,
          p.primarioClaro,
          '$quien reservó $esp',
        ),
      );
      if (r.horaEntrada != null) {
        eventos.add(
          _Evento(
            r.horaEntrada!,
            Icons.login,
            p.exito,
            '$quien entró a $esp'
            '${r.entradaPor != null ? ' · validó ${_nombre(r.entradaPor)}' : ''}',
          ),
        );
      }
      if (r.horaSalida != null) {
        eventos.add(
          _Evento(
            r.horaSalida!,
            Icons.logout,
            p.textoSecundario,
            '$quien salió de $esp',
          ),
        );
      }
      final fin = r.finalizadaEn;
      if (fin != null) {
        switch (r.estado) {
          case EstadoReserva.expirada:
            eventos.add(
              _Evento(
                fin,
                Icons.timer_off_outlined,
                p.errorTexto,
                'Venció la reserva de $quien ($esp)',
              ),
            );
          case EstadoReserva.cancelada:
            eventos.add(
              _Evento(
                fin,
                Icons.cancel_outlined,
                p.aviso,
                '$quien canceló su reserva ($esp)',
              ),
            );
          case EstadoReserva.canceladaAdmin:
            eventos.add(
              _Evento(
                fin,
                Icons.cancel_outlined,
                p.aviso,
                '${_nombre(r.canceladaPor)} canceló la reserva de $quien ($esp)',
              ),
            );
          default:
            break;
        }
      }
    }
    return eventos;
  }

  Widget _filaEvento(Paleta p, _Evento e, DateTime ahora) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(e.icono, size: 16, color: e.color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(e.texto, style: TextStyle(color: p.texto, fontSize: 12)),
        ),
        const SizedBox(width: 8),
        Text(
          _hace(e.cuando, ahora),
          style: TextStyle(color: p.textoTenue, fontSize: 10.5),
        ),
      ],
    ),
  );

  static String _hace(DateTime cuando, DateTime ahora) {
    final d = ahora.difference(cuando.toLocal());
    if (d.inMinutes < 1) return 'ahora';
    if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'hace ${d.inHours} h';
    final f = cuando.toLocal();
    return '${f.day}/${f.month}';
  }

  Widget _cuentas(Paleta p, EstadoParqueadero estado, DateTime ahora) {
    final usuarios = _usuarios.where((u) => u.rol == RolUsuario.usuario);
    final personal = _usuarios.where((u) => u.rol != RolUsuario.usuario);
    final nuevos = usuarios.where(
      (u) =>
          u.fechaRegistro != null &&
          ahora.difference(u.fechaRegistro!) < const Duration(days: 7),
    );
    return _tarjeta(
      p,
      titulo: 'Cuentas y ajustes',
      icono: Icons.people_outline,
      color: p.primarioClaro,
      accion: ('Gestión', () => widget.onIrA(DestinoPanel.gestion)),
      child: Column(
        children: [
          Row(
            children: [
              _cifra(p, usuarios.length, 'Usuarios', p.primario),
              _cifra(p, nuevos.length, 'Nuevos (7 d)', p.exito),
              _cifra(p, personal.length, 'Personal', p.morado),
              _cifra(
                p,
                estado.suspensionesVigentes.length,
                'Suspendidas',
                p.errorTexto,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 16, color: p.textoSecundario),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Duración de la reserva: '
                  '${ConfiguracionService.duracionReserva.inMinutes} min',
                  style: TextStyle(color: p.textoSecundario, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---- Piezas ------------------------------------------------------------

  Widget _cifra(Paleta p, int valor, String texto, Color color) => Expanded(
    child: Column(
      children: [
        Text(
          '$valor',
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textoTenue, fontSize: 10),
        ),
      ],
    ),
  );

  Widget _tarjeta(
    Paleta p, {
    String? titulo,
    IconData? icono,
    Color? color,
    Color? borde,
    (String, VoidCallback)? accion,
    required Widget child,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: p.superficie,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: borde?.withOpacity(0.5) ?? p.borde),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (titulo != null) ...[
          Row(
            children: [
              Icon(icono, size: 18, color: color ?? p.primarioClaro),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    color: p.texto,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (accion != null)
                TextButton(
                  onPressed: accion.$2,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    '${accion.$1} ›',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        child,
      ],
    ),
  );
}

/// De dónde lee el Centro de control (Firebase, o datos de ejemplo).
class FuentesCentroControl {
  const FuentesCentroControl({
    required this.espacios,
    required this.reservas,
    required this.usuarios,
    required this.suspensiones,
    required this.historial,
  });

  factory FuentesCentroControl.firebase() => FuentesCentroControl(
    espacios: EspacioService().escucharEspacios(),
    reservas: ReservaService().escucharReservas(),
    usuarios: UsuarioService().escucharUsuarios(),
    suspensiones: SuspensionService().escucharSuspensiones(),
    historial: AuditoriaService().escucharHistorial(),
  );

  final Stream<List<Espacio>> espacios;
  final Stream<List<Reserva>> reservas;
  final Stream<List<Usuario>> usuarios;
  final Stream<Map<String, Suspension>> suspensiones;
  final Stream<List<RegistroAuditoria>> historial;
}

class _Evento {
  const _Evento(this.cuando, this.icono, this.color, this.texto);

  final DateTime cuando;
  final IconData icono;
  final Color color;
  final String texto;
}
