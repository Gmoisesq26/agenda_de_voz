import 'package:flutter/services.dart';

class AlarmaNativaService {
  AlarmaNativaService._();

  static final AlarmaNativaService instance = AlarmaNativaService._();

  static const MethodChannel _canal = MethodChannel(
    'com.example.agenda_de_voz/alarma',
  );

  /// Programa la alarma usando una fecha Unix en milisegundos.
  Future<bool> programarAlarma(DateTime fecha) async {
    try {
      final resultado = await _canal.invokeMethod<bool>('programarAlarma', {
        'timestamp': fecha.millisecondsSinceEpoch,
      });

      return resultado ?? false;
    } on PlatformException catch (e) {
      print('Error al programar alarma: ${e.message}');
      return false;
    }
  }

  /// Cancela la alarma que estaba programada.
  Future<bool> cancelarAlarma() async {
    try {
      return await _canal.invokeMethod<bool>('cancelarAlarma') ?? false;
    } on PlatformException catch (e) {
      print('Error al cancelar alarma: ${e.message}');
      return false;
    }
  }

  /// Detiene el sonido y la vibración.
  Future<bool> detenerAlarma() async {
    try {
      return await _canal.invokeMethod<bool>('detenerAlarma') ?? false;
    } on PlatformException catch (e) {
      print('Error al detener alarma: ${e.message}');
      return false;
    }
  }

  /// Detiene la alarma y la programa nuevamente en cinco minutos.
  Future<bool> posponerAlarma() async {
    try {
      return await _canal.invokeMethod<bool>('posponerAlarma') ?? false;
    } on PlatformException catch (e) {
      print('Error al posponer alarma: ${e.message}');
      return false;
    }
  }

  /// Comprueba si Android permite programar alarmas exactas.
  Future<bool> puedeProgramarExactas() async {
    try {
      return await _canal.invokeMethod<bool>('puedeProgramarExactas') ?? false;
    } on PlatformException catch (e) {
      print('Error al consultar permiso: ${e.message}');
      return false;
    }
  }

  /// Solicita al usuario el permiso de alarmas exactas.
  Future<bool> solicitarPermisoAlarmas() async {
    try {
      return await _canal.invokeMethod<bool>('solicitarPermisoAlarmas') ??
          false;
    } on PlatformException catch (e) {
      print('Error al solicitar permiso: ${e.message}');
      return false;
    }
  }

  /// Programa una alarma de prueba independiente.
  Future<bool> programarPrueba() async {
    try {
      final resultado = await _canal.invokeMethod<bool>('programarPrueba', {
        'timestamp': DateTime.now()
            .add(const Duration(seconds: 5))
            .millisecondsSinceEpoch,
      });

      return resultado ?? false;
    } on PlatformException catch (e) {
      print('Error al programar alarma de prueba: ${e.message}');
      return false;
    }
  }
}
