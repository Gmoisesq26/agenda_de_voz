import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';

import 'ajustes_controller.dart';
import 'agenda_controller.dart';

enum EstadoVoz { detenido, leyendo, pausado }

class VozController extends ChangeNotifier {
  final FlutterTts _tts = FlutterTts();

  EstadoVoz estado = EstadoVoz.detenido;
  List<String> _frases = [];
  int _indice = 0;
  int _sesion = 0; // sirve para cancelar una lectura en curso

  String get fraseActual =>
      (_frases.isNotEmpty && _indice < _frases.length) ? _frases[_indice] : '';

  /// Avance de la lectura (0 a 1), para la barra de progreso.
  double get progreso =>
      _frases.isEmpty ? 0 : (_indice / _frases.length).clamp(0.0, 1.0);

  /// Salta a la siguiente actividad.
  Future<void> siguiente() async {
    if (estado == EstadoVoz.detenido || _frases.isEmpty) return;
    final nuevo = _indice + 1;

    if (estado == EstadoVoz.pausado) {
      // En pausa: solo se mueve la posición y sigue en pausa.
      if (nuevo >= _frases.length) {
        await detener();
        return;
      }
      _indice = nuevo;
      notifyListeners();
      return;
    }

    // Leyendo: se corta la frase actual y se sigue con la siguiente.
    _sesion++;
    await _tts.stop();
    if (nuevo >= _frases.length) {
      await detener();
      return;
    }
    _indice = nuevo;
    await _reproducir();
  }

  /// Regresa a la actividad anterior.
  Future<void> anterior() async {
    if (estado == EstadoVoz.detenido || _frases.isEmpty) return;
    final nuevo = _indice > 0 ? _indice - 1 : 0;

    if (estado == EstadoVoz.pausado) {
      _indice = nuevo;
      notifyListeners();
      return;
    }

    _sesion++;
    await _tts.stop();
    _indice = nuevo;
    await _reproducir();
  }

  Future<void> init() async {
    await _tts.awaitSpeakCompletion(true);
    await aplicarAjustes();
  }

  Future<void> aplicarAjustes() async {
    await _tts.setLanguage(ajustes.idioma);
    await _tts.setSpeechRate(ajustes.velocidad);
    await _tts.setPitch(ajustes.tono);
  }

  Future<void> probar() async {
    await detener();
    await aplicarAjustes();
    await _tts.speak('Hola, así sonará la lectura de tu agenda.');
  }

  List<String> _construirFrases({bool matutino = false}) {
    final eventos = agenda.deHoy;
    final saludo = matutino ? ['Buenos días.'] : <String>[];

    if (eventos.isEmpty) {
      return [...saludo, 'No tienes actividades programadas para hoy.'];
    }

    final n = eventos.length;
    final frases = <String>[
      ...saludo,
      n == 1 ? 'Hoy tienes una actividad.' : 'Hoy tienes $n actividades.',
    ];

    for (final e in eventos) {
      final hora = DateFormat('H:mm').format(e.inicio);
      var frase = 'A las $hora, ${e.titulo}.';
      if (e.descripcion.isNotEmpty) frase += ' ${e.descripcion}.';
      if (e.completado) frase += ' Ya está completada.';
      frases.add(frase);
    }
    return frases;
  }

  Future<void> leer({bool matutino = false}) async {
    _frases = _construirFrases(matutino: matutino);
    _indice = 0;
    await _reproducir();
  }

  Future<void> _reproducir() async {
    final sesion = ++_sesion;
    estado = EstadoVoz.leyendo;
    notifyListeners();

    await aplicarAjustes();

    while (_indice < _frases.length) {
      await _tts.speak(_frases[_indice]);
      if (sesion != _sesion) return; // se pausó, detuvo o repitió
      _indice++;
      notifyListeners();
    }

    estado = EstadoVoz.detenido;
    _indice = 0;
    notifyListeners();
  }

  Future<void> pausar() async {
    if (estado != EstadoVoz.leyendo) return;
    _sesion++;
    await _tts.stop();
    estado = EstadoVoz.pausado;
    notifyListeners();
  }

  Future<void> reanudar() async {
    if (estado != EstadoVoz.pausado) return;
    await _reproducir();
  }

  Future<void> repetir() async {
    _sesion++;
    await _tts.stop();
    await leer();
  }

  Future<void> detener() async {
    _sesion++;
    await _tts.stop();
    estado = EstadoVoz.detenido;
    _indice = 0;
    notifyListeners();
  }
}

final voz = VozController();
