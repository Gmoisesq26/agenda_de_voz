import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'google_calendar_service.dart';
import 'outlook_calendar_service.dart';
import 'sincronizacion.dart';

class SincronizacionAutomatica with WidgetsBindingObserver {
  static const _intervalo = Duration(minutes: 5);
  static const _minimoEntreSincronizaciones = Duration(seconds: 45);

  /// Hora de la última sincronización correcta.
  final ValueNotifier<DateTime?> ultimaSincronizacion =
      ValueNotifier<DateTime?>(null);

  /// true mientras se está sincronizando.
  final ValueNotifier<bool> sincronizando = ValueNotifier<bool>(false);

  Timer? _temporizador;
  Future<void>? _actual; // sincronización en curso, si hay

  /// Llamar una vez, después de runApp().
  void iniciar() {
    WidgetsBinding.instance.addObserver(this);
    _arrancarTemporizador();
    unawaited(sincronizarTodo());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      _arrancarTemporizador();
      unawaited(sincronizarTodo());
    } else if (estado == AppLifecycleState.paused) {
      _temporizador?.cancel();
    }
  }

  void _arrancarTemporizador() {
    _temporizador?.cancel();
    _temporizador = Timer.periodic(
      _intervalo,
      (_) => unawaited(sincronizarTodo()),
    );
  }

  /// Si ya hay una sincronización en curso, espera a esa en lugar de lanzar otra.
  /// [forzar] ignora el mínimo entre sincronizaciones.
  Future<void> sincronizarTodo({bool forzar = false}) {
    return _actual ??= _sincronizar(forzar: forzar)
        .whenComplete(() => _actual = null);
  }

  Future<void> _sincronizar({required bool forzar}) async {
    final ultima = ultimaSincronizacion.value;
    if (!forzar &&
        ultima != null &&
        DateTime.now().difference(ultima) < _minimoEntreSincronizaciones) {
      return;
    }
    if (!googleCalendar.conectado && !outlookCalendar.conectado) return;

    sincronizando.value = true;
    var alguno = false;

    try {
      if (googleCalendar.conectado) {
        try {
          await sincronizarGoogle(interactivo: false);
          alguno = true;
        } catch (e) {
          debugPrint('Auto-sync Google: $e');
        }
      }
      if (outlookCalendar.conectado) {
        try {
          await sincronizarOutlook();
          alguno = true;
        } catch (e) {
          debugPrint('Auto-sync Outlook: $e');
        }
      }
      if (alguno) ultimaSincronizacion.value = DateTime.now();
    } finally {
      sincronizando.value = false;
    }
  }
}

final sincronizacionAuto = SincronizacionAutomatica();
