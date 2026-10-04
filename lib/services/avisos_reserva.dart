import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_datos;
import 'package:timezone/timezone.dart' as tz;

import '../models/horario.dart';
import 'reloj_servidor.dart';

/// Aviso en el celular antes de que venza la reserva ("Te quedan 2
/// minutos…"). Es una notificación local: no necesita servidor y suena
/// aunque la app esté cerrada.
///
/// Hay una sola reserva vigente por cuenta, así que se usa un solo aviso
/// (id fijo): programar de nuevo reemplaza al anterior.
class AvisosReserva {
  AvisosReserva._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 7101;
  static const _canal = AndroidNotificationDetails(
    'reserva_por_vencer',
    'Reserva por vencer',
    channelDescription:
        'Aviso antes de que venza tu reserva para que alcances a validar el QR',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_notificacion',
    color: Color(0xFF3A7D10),
  );

  static bool _iniciado = false;
  static bool _permisoPedido = false;

  /// Se llama una vez al abrir la app.
  static Future<void> iniciar() async {
    if (_iniciado || kIsWeb) return;
    try {
      tz_datos.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notificacion'),
        ),
      );
      _iniciado = true;
    } catch (e) {
      debugPrint('No se pudieron iniciar los avisos: $e');
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Pide el permiso de notificaciones (Android 13+). Devuelve si quedó
  /// permitido.
  static Future<bool> pedirPermiso() async {
    _permisoPedido = true;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  static Future<bool> permitidas() async =>
      await _android?.areNotificationsEnabled() ?? false;

  /// Avisos a la hora exacta (si no, Android puede retrasarlos unos minutos).
  static Future<bool> exactosPermitidos() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  /// Abre el ajuste "Alarmas y recordatorios" del celular.
  static Future<void> pedirExactos() async =>
      _android?.requestExactAlarmsPermission();

  /// Cuándo avisar: 2 minutos antes de vencer, o a mitad de la reserva si
  /// dura 4 minutos o menos. Cálculo puro (se prueba aparte).
  static DateTime momentoDelAviso({
    required DateTime creada,
    required DateTime vence,
  }) {
    final duracion = vence.difference(creada);
    final antes = duracion <= const Duration(minutes: 4)
        ? duracion ~/ 2
        : const Duration(minutes: 2);
    return vence.subtract(antes);
  }

  /// Programa (o reprograma) el aviso de la reserva que vence en [vence].
  static Future<void> programar({
    required String codigoEspacio,
    required DateTime vence,
    DateTime? creada,
  }) async {
    if (!_iniciado) await iniciar();
    if (!_iniciado) return;
    try {
      if (!_permisoPedido && !await permitidas()) await pedirPermiso();
      // Todo en hora del servidor (la misma del contador del QR)…
      final ahora = RelojServidor.ahora().toUtc();
      final momento = momentoDelAviso(
        creada: creada?.toUtc() ?? ahora,
        vence: vence.toUtc(),
      );
      if (!momento.isAfter(ahora)) return;
      // …pero la alarma la dispara el reloj del celular: si va adelantado o
      // atrasado, se corrige (antes el aviso llegaba minutos antes o después).
      final alarma = RelojServidor.enRelojDelCelular(momento);
      final horaVence = HorarioParqueadero.hora(_minutoColombia(vence));
      await _plugin.zonedSchedule(
        id: _id,
        title: 'Tu reserva está por vencer',
        // La hora exacta sigue siendo cierta aunque Android entregue el
        // aviso con algo de retraso.
        body:
            'Valida tu QR en la entrada antes de las $horaVence (espacio '
            '$codigoEspacio). Si no alcanzas a llegar, cancélala para '
            'liberar el espacio.',
        scheduledDate: tz.TZDateTime.from(alarma, tz.UTC),
        notificationDetails: const NotificationDetails(android: _canal),
        androidScheduleMode: await exactosPermitidos()
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('No se pudo programar el aviso: $e');
    }
  }

  static int _minutoColombia(DateTime instante) {
    final c = HorarioParqueadero.enColombia(instante);
    return c.hour * 60 + c.minute;
  }

  /// Quita el aviso (la reserva se validó, se canceló o venció).
  static Future<void> cancelar() async {
    if (!_iniciado) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (e) {
      debugPrint('No se pudo cancelar el aviso: $e');
    }
  }
}
