import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AjustesController extends ChangeNotifier {
  // Voz
  String idioma = 'es-MX';
  double velocidad = 0.5;
  double tono = 1.0;

  // Recordatorios
  bool notificaciones = true;
  int minutosAntes = 15;

  // Agenda matutina
  bool matutinaActiva = false;
  int matutinaHora = 7;
  int matutinaMinuto = 0;
  Set<int> matutinaDias = {1, 2, 3, 4, 5}; // 1 = lunes ... 7 = domingo

  String get matutinaHoraTexto =>
      '${matutinaHora.toString().padLeft(2, '0')}:'
      '${matutinaMinuto.toString().padLeft(2, '0')}';

  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    idioma = prefs.getString('voz_idioma') ?? 'es-MX';
    velocidad = prefs.getDouble('voz_velocidad') ?? 0.5;
    tono = prefs.getDouble('voz_tono') ?? 1.0;
    notificaciones = prefs.getBool('notif_activas') ?? true;
    minutosAntes = prefs.getInt('notif_minutos') ?? 15;
    matutinaActiva = prefs.getBool('mat_activa') ?? false;
    matutinaHora = prefs.getInt('mat_hora') ?? 7;
    matutinaMinuto = prefs.getInt('mat_minuto') ?? 0;
    matutinaDias =
        (prefs.getStringList('mat_dias') ?? ['1', '2', '3', '4', '5'])
            .map(int.parse)
            .toSet();
    notifyListeners();
  }

  /// Cambia valores en memoria (los sliders llaman a esto mientras se arrastran).
  void actualizar({
    String? idioma,
    double? velocidad,
    double? tono,
    bool? notificaciones,
    int? minutosAntes,
    bool? matutinaActiva,
    int? matutinaHora,
    int? matutinaMinuto,
    Set<int>? matutinaDias,
  }) {
    if (idioma != null) this.idioma = idioma;
    if (velocidad != null) this.velocidad = velocidad;
    if (tono != null) this.tono = tono;
    if (notificaciones != null) this.notificaciones = notificaciones;
    if (minutosAntes != null) this.minutosAntes = minutosAntes;
    if (matutinaActiva != null) this.matutinaActiva = matutinaActiva;
    if (matutinaHora != null) this.matutinaHora = matutinaHora;
    if (matutinaMinuto != null) this.matutinaMinuto = matutinaMinuto;
    if (matutinaDias != null) this.matutinaDias = matutinaDias;
    notifyListeners();
  }

  /// Guarda en el teléfono.
  Future<void> guardar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('voz_idioma', idioma);
    await prefs.setDouble('voz_velocidad', velocidad);
    await prefs.setDouble('voz_tono', tono);
    await prefs.setBool('notif_activas', notificaciones);
    await prefs.setInt('notif_minutos', minutosAntes);
    await prefs.setBool('mat_activa', matutinaActiva);
    await prefs.setInt('mat_hora', matutinaHora);
    await prefs.setInt('mat_minuto', matutinaMinuto);
    await prefs.setStringList(
      'mat_dias',
      (matutinaDias.toList()..sort()).map((d) => d.toString()).toList(),
    );
  }
}

final ajustes = AjustesController();
