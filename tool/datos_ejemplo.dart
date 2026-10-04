// Datos de ejemplo (ficticios) para ver el Centro de control y los reportes
// en la vista previa, sin Firebase.
import 'dart:math';

import 'package:geopark/models/espacio.dart';
import 'package:geopark/models/registro_auditoria.dart';
import 'package:geopark/models/reserva.dart';
import 'package:geopark/models/suspension.dart';
import 'package:geopark/models/usuario.dart';

class DatosEjemplo {
  DatosEjemplo() {
    _generar();
  }

  final _azar = Random(7);
  final espacios = <Espacio>[];
  final reservas = <Reserva>[];
  final usuarios = <Usuario>[];
  final suspensiones = <String, Suspension>{};
  final historial = <RegistroAuditoria>[];

  static const _nombres = [
    ('Jhon Emerson', 'Blanco Pineda'),
    ('Laura', 'Gómez Rueda'),
    ('Andrés Felipe', 'Díaz Mora'),
    ('Valentina', 'Rojas Pérez'),
    ('Camilo', 'Suárez'),
    ('María José', 'Ortiz Navas'),
    ('Sebastián', 'Parra León'),
    ('Daniela', 'Mantilla Cruz'),
  ];

  void _generar() {
    final ahora = DateTime.now();
    for (var i = 0; i < _nombres.length; i++) {
      final (n, a) = _nombres[i];
      usuarios.add(
        Usuario(
          id: 'u$i',
          nombre: '$n $a',
          nombres: n,
          apellidos: a,
          email: 'usuario$i@uts.edu.co',
          placa: 'ABC1${i}D',
          fechaRegistro: ahora.subtract(Duration(days: i * 4 + 1)),
        ),
      );
    }
    usuarios
      ..add(
        const Usuario(
          id: 'adm1',
          nombre: 'Portería Norte',
          email: 'p@uts.edu.co',
          placa: '',
          rol: RolUsuario.admin,
        ),
      )
      ..add(
        const Usuario(
          id: 'sup1',
          nombre: 'Super Admin',
          email: 's@uts.edu.co',
          placa: '',
          rol: RolUsuario.superAdmin,
        ),
      );

    // Reservas de los últimos 30 días, con más uso a las 7 y a las 13 h.
    const horas = [6, 7, 7, 7, 8, 8, 9, 10, 11, 12, 13, 13, 14, 16, 18];
    for (var d = 29; d >= 0; d--) {
      final dia = ahora.subtract(Duration(days: d));
      if (dia.weekday == DateTime.sunday) continue;
      final cantidad = 6 + _azar.nextInt(8);
      for (var k = 0; k < cantidad; k++) {
        final hora = horas[_azar.nextInt(horas.length)];
        final creada = DateTime(
          dia.year,
          dia.month,
          dia.day,
          hora,
          _azar.nextInt(60),
        );
        if (creada.isAfter(ahora)) continue;
        final llegada = 60 + _azar.nextInt(560);
        final uid = 'u${_azar.nextInt(_nombres.length)}';
        final sotano = _azar.nextBool() ? 1 : 2;
        final numero = 1 + _azar.nextInt(100);
        // Quien reserva desde más lejos deja vencer más.
        final vence = _azar.nextDouble() < (llegada > 360 ? 0.35 : 0.08);
        final cancela = !vence && _azar.nextDouble() < 0.07;
        final reciente = ahora.difference(creada) < const Duration(minutes: 40);
        final real = Duration(
          seconds: (llegada * (0.8 + _azar.nextDouble() * 0.6)).round(),
        );
        EstadoReserva estado;
        DateTime? entrada, salida, fin;
        if (reciente) {
          estado = _azar.nextBool()
              ? EstadoReserva.activa
              : EstadoReserva.enCurso;
          if (estado == EstadoReserva.enCurso) entrada = creada.add(real);
        } else if (vence) {
          estado = EstadoReserva.expirada;
          fin = creada.add(const Duration(minutes: 10));
        } else if (cancela) {
          estado = EstadoReserva.cancelada;
          fin = creada.add(Duration(minutes: 1 + _azar.nextInt(8)));
        } else {
          estado = EstadoReserva.completada;
          entrada = creada.add(real);
          salida = entrada.add(Duration(hours: 1 + _azar.nextInt(6)));
          fin = salida;
        }
        reservas.add(
          Reserva(
            numeroReserva: 'RES-${creada.millisecondsSinceEpoch}-$k',
            usuarioId: uid,
            espacioId: Espacio.idPara(sotano, numero),
            sotano: sotano,
            numero: numero,
            estado: estado,
            fecha: '',
            horaInicio: '',
            fechaReserva: creada,
            fechaExpiracion: creada.add(const Duration(minutes: 10)),
            horaEntrada: entrada,
            horaSalida: salida,
            distanciaEstimada: (llegada * 6.5).round(),
            tiempoEstimadoLlegada: llegada,
            llegadaConTrafico: _azar.nextDouble() < 0.85,
            entradaPor: entrada == null
                ? null
                : (_azar.nextBool() ? 'adm1' : 'sup1'),
            salidaPor: salida == null ? null : 'adm1',
            canceladaPor: estado == EstadoReserva.cancelada ? uid : null,
            finalizadaEn: fin,
          ),
        );
      }
    }

    // Espacios: estado actual a partir de las reservas vigentes.
    final vigentes = {
      for (final r in reservas)
        if (r.estaVigente) r.espacioId: r,
    };
    for (var s = 1; s <= 2; s++) {
      for (var n = 1; n <= 100; n++) {
        final id = Espacio.idPara(s, n);
        final r = vigentes[id];
        espacios.add(
          Espacio(
            id: id,
            sotano: s,
            numero: n,
            estado: r == null
                ? (_azar.nextDouble() < 0.18
                      ? EstadoEspacio.ocupado
                      : EstadoEspacio.disponible)
                : r.estado == EstadoReserva.activa
                ? EstadoEspacio.reservado
                : EstadoEspacio.ocupado,
            reservaId: r?.id,
            expiraEn: r?.estado == EstadoReserva.activa
                ? r!.fechaExpiracion
                : null,
            fueraDeServicio: id == 'S2-045' || id == 'S1-099',
          ),
        );
      }
    }
    // Un espacio bloqueado por una reserva que ya terminó (para ver la alerta).
    final i = espacios.indexWhere((e) => e.id == 'S1-031');
    espacios[i] = Espacio(
      id: 'S1-031',
      sotano: 1,
      numero: 31,
      estado: EstadoEspacio.reservado,
      reservaId: reservas
          .firstWhere((r) => r.estado == EstadoReserva.cancelada)
          .id,
      expiraEn: ahora.add(const Duration(minutes: 3)),
    );

    suspensiones['u6'] = Suspension(
      uid: 'u6',
      motivo: 'Dejó vencer varias reservas',
      por: 'sup1',
      indefinida: false,
      desde: ahora.subtract(const Duration(days: 6)),
      hasta: ahora.add(const Duration(hours: 10)),
    );
    historial.addAll([
      RegistroAuditoria(
        id: 'L2',
        accion: AccionAuditoria.suspenderCuenta,
        espacioId: '',
        usuarioId: 'u6',
        superAdminId: 'sup1',
        motivo: 'Dejó vencer varias reservas',
        fecha: ahora.subtract(const Duration(days: 6)),
      ),
      RegistroAuditoria(
        id: 'L1',
        accion: AccionAuditoria.inhabilitarEspacio,
        espacioId: 'S2-045',
        usuarioId: '',
        superAdminId: 'sup1',
        motivo: 'Inhabilitado',
        fecha: ahora.subtract(const Duration(days: 9)),
      ),
    ]);
  }
}
