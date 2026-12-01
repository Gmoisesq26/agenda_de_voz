import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../controllers/agenda_controller.dart';
import '../controllers/ajustes_controller.dart';

class NotificacionesService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _listo = false;
  String _ultimaFirma = '';
  Timer? _temporizador;

  static const _detalles = NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios de actividades',
      channelDescription: 'Avisos antes de cada actividad de tu agenda',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> inicializar() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _listo = true;

    if (ajustes.notificaciones) await pedirPermiso();

    // Reprogramar cuando cambien los eventos o los ajustes.
    agenda.addListener(reprogramarPronto);
    ajustes.addListener(reprogramarPronto);
    await reprogramar();
  }

  /// Pide el permiso de notificaciones (Android 13 o superior).
  Future<bool> pedirPermiso() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final concedido = await android?.requestNotificationsPermission();
    return concedido ?? true;
  }

  void reprogramarPronto() {
    _temporizador?.cancel();
    _temporizador = Timer(const Duration(milliseconds: 800), reprogramar);
  }

  Future<void> reprogramar() async {
    if (!_listo) return;

    final pendientes = agenda.todos.where((e) => !e.completado).toList();
    final firma =
        '${ajustes.notificaciones}|${ajustes.minutosAntes}|'
        '${pendientes.map((e) => '${e.id}@${e.inicio.millisecondsSinceEpoch}').join(',')}';
    if (firma == _ultimaFirma) return; // nada cambió
    _ultimaFirma = firma;

    await _plugin.cancelAll();
    if (!ajustes.notificaciones) return;

    final modo = await _modoProgramacion();
    final ahora = DateTime.now();
    var id = 1;

    for (final e in pendientes) {
      if (id > 60) break; // límite razonable (iOS permite 64)

      final aviso = e.inicio.subtract(Duration(minutes: ajustes.minutosAntes));
      if (!aviso.isAfter(ahora)) continue;

      try {
        await _plugin.zonedSchedule(
          id: id,
          title: e.titulo,
          body:
              'Comienza a las ${DateFormat('HH:mm').format(e.inicio)} · '
              '${e.nombreOrigen}',
          scheduledDate: _comoTZ(aviso),
          notificationDetails: _detalles,
          androidScheduleMode: modo,
          payload: e.id,
        );
        id++;
      } catch (err) {
        debugPrint('No se pudo programar "${e.titulo}": $err');
      }
    }
  }

  /// Notificación de prueba en 5 segundos.
  Future<void> probar() async {
    await pedirPermiso();
    final modo = await _modoProgramacion();
    await _plugin.zonedSchedule(
      id: 0,
      title: 'Agenda de Voz',
      body: 'Así se verán tus recordatorios.',
      scheduledDate: _comoTZ(DateTime.now().add(const Duration(seconds: 5))),
      notificationDetails: _detalles,
      androidScheduleMode: modo,
    );
  }

  /// Usa alarma exacta si el sistema lo permite; si no, una aproximada.
  Future<AndroidScheduleMode> _modoProgramacion() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exacto = await android?.canScheduleExactNotifications() ?? false;
    return exacto
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// El instante es el mismo; solo lo expresamos en UTC, así no hace falta
  /// un plugin para averiguar la zona horaria del teléfono.
  tz.TZDateTime _comoTZ(DateTime fecha) {
    final u = fecha.toUtc();
    return tz.TZDateTime.utc(
      u.year,
      u.month,
      u.day,
      u.hour,
      u.minute,
      u.second,
    );
  }
}

final notificaciones = NotificacionesService();
