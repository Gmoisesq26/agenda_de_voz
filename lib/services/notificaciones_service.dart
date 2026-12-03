import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../controllers/agenda_controller.dart';
import '../controllers/ajustes_controller.dart';
import '../controllers/navegacion.dart';
import '../controllers/voz_controller.dart';
import 'sincronizacion_automatica.dart';
import 'alarma_nativa_service.dart';

class NotificacionesService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _listo = false;
  bool _lanzadoPorMatutina = false;
  int? _idLanzamiento;
  String _ultimaFirma = '';
  Timer? _temporizador;

  static const _idPruebaMatutina = 999;
  static const _idMatutina = 1000; // 1000, 1001, ... una por día
  static const _diasAdelante = 14;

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

  static final _detallesMatutina = NotificationDetails(
    android: AndroidNotificationDetails(
      'agenda_matutina_alarma_v2',
      'Alarma de agenda matutina',
      channelDescription: 'Alarma diaria con sonido y vibración para tu agenda',

      importance: Importance.max,
      priority: Priority.max,

      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,

      playSound: true,
      enableVibration: true,

      fullScreenIntent: true,
      visibility: NotificationVisibility.public,

      additionalFlags: Int32List.fromList(<int>[4]),
      timeoutAfter: 60000,
    ),
    iOS: const DarwinNotificationDetails(),
  );

  Future<void> inicializar() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: _alTocar,
    );
    _listo = true;

    // ¿La app se abrió porque sonó o tocaron la alarma matutina?
    final lanzamiento = await _plugin.getNotificationAppLaunchDetails();
    _lanzadoPorMatutina =
        (lanzamiento?.didNotificationLaunchApp ?? false) &&
        lanzamiento?.notificationResponse?.payload == 'matutina';
    _idLanzamiento = lanzamiento?.notificationResponse?.id;

    if (ajustes.notificaciones || ajustes.matutinaActiva) {
      await pedirPermiso();
    }

    agenda.addListener(reprogramarPronto);
    ajustes.addListener(reprogramarPronto);
    await reprogramar();
  }

  /// Llamar justo después de runApp().
  void atenderLanzamiento() {
    if (_lanzadoPorMatutina) {
      _lanzadoPorMatutina = false;
      escucharResumenMatutino(idNotificacion: _idLanzamiento);
    }
  }

  void _alTocar(NotificationResponse respuesta) {
    if (respuesta.payload == 'matutina') {
      escucharResumenMatutino(idNotificacion: respuesta.id);
    }
  }

  /// Apaga la alarma (si venía de una), sincroniza los calendarios y lee el
  /// resumen del día con los eventos más recientes.
  Future<void> escucharResumenMatutino({int? idNotificacion}) async {
    // Apaga el sonido de la alarma antes de hablar.
    if (idNotificacion != null) await _plugin.cancel(id: idNotificacion);
    pestanaActual.value = 1; // pestaña Voz

    try {
      await sincronizacionAuto
          .sincronizarTodo(forzar: true)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Sin internet o tardó demasiado: se lee lo que ya hay guardado.
    }

    voz.leer(matutino: true);
  }

  Future<bool> pedirPermiso() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final concedido = await android?.requestNotificationsPermission();
    return concedido ?? true;
  }

  /// Permiso para que la alarma encienda la pantalla (Android 14 o superior).
  Future<void> pedirPermisoAlarma() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestFullScreenIntentPermission();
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
        '${ajustes.matutinaActiva}|${ajustes.matutinaHora}:${ajustes.matutinaMinuto}|'
        '${(ajustes.matutinaDias.toList()..sort()).join()}|'
        '${pendientes.map((e) => '${e.id}@${e.inicio.millisecondsSinceEpoch}').join(',')}';

    if (firma == _ultimaFirma) return;
    _ultimaFirma = firma;

    // Cancela las notificaciones anteriores de Flutter.
    await _plugin.cancelAll();

    // Cancela las alarmas nativas programadas anteriormente.
    await AlarmaNativaService.instance.cancelarAlarma();

    final modo = await _modoProgramacion();

    // Conserva los recordatorios normales de actividades.
    if (ajustes.notificaciones) {
      await _programarRecordatorios(pendientes, modo);
    }

    // Programa las alarmas matutinas mediante Android.
    if (ajustes.matutinaActiva) {
      await _programarMatutinas();
    }
  }

  Future<void> _programarRecordatorios(
    List<dynamic> pendientes,
    AndroidScheduleMode modo,
  ) async {
    final ahora = DateTime.now();
    var id = 1;

    for (final e in pendientes) {
      if (id > 60) break;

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

  Future<void> _programarMatutinas() async {
    if (!ajustes.matutinaActiva) return;

    final servicio = AlarmaNativaService.instance;

    // Android necesita permiso para programar alarmas exactas.
    final permiso = await servicio.puedeProgramarExactas();

    if (!permiso) {
      debugPrint(
        'No se programaron las alarmas: falta el permiso de alarmas exactas.',
      );
      return;
    }

    final ahora = DateTime.now();
    var programadas = 0;

    for (var d = 0; d <= _diasAdelante; d++) {
      final momento = DateTime(
        ahora.year,
        ahora.month,
        ahora.day + d,
        ajustes.matutinaHora,
        ajustes.matutinaMinuto,
      );

      if (!momento.isAfter(ahora)) continue;

      if (!ajustes.matutinaDias.contains(momento.weekday)) {
        continue;
      }

      final correcto = await servicio.programarAlarma(momento);

      if (correcto) {
        programadas++;
      } else {
        debugPrint('No se pudo programar la alarma del ${momento.toString()}');
      }
    }

    debugPrint('Alarmas matutinas programadas: $programadas');
  }

  /// Próxima alarma matutina (para mostrarla en pantalla).
  DateTime? proximaMatutina() {
    if (!ajustes.matutinaActiva || ajustes.matutinaDias.isEmpty) return null;
    final ahora = DateTime.now();
    for (var d = 0; d <= 7; d++) {
      final m = DateTime(
        ahora.year,
        ahora.month,
        ahora.day + d,
        ajustes.matutinaHora,
        ajustes.matutinaMinuto,
      );
      if (m.isAfter(ahora) && ajustes.matutinaDias.contains(m.weekday)) {
        return m;
      }
    }
    return null;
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

  /// Alarma matutina de prueba en 5 segundos.
  Future<bool> probarMatutina() async {
    await pedirPermiso();

    final servicio = AlarmaNativaService.instance;

    var permiso = await servicio.puedeProgramarExactas();

    if (!permiso) {
      await servicio.solicitarPermisoAlarmas();
      return false;
    }

    return await servicio.programarPrueba();
  }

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

  /// El instante es el mismo; solo lo expresamos en UTC.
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
