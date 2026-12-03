import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/evento.dart';

class GoogleCalendarService {
  static const _scopes = ['https://www.googleapis.com/auth/calendar.readonly'];

  // ID de cliente de tipo "Aplicación web" (el mismo que ya tenías)
  static const _serverClientId =
      '749977102291-rn40fama4dajq9eu2tilkkoa57vsq6ct.apps.googleusercontent.com';

  static const _kCorreo = 'google_correo';

  GoogleSignInAccount? _usuario;
  String? _correoGuardado;
  bool _inicializado = false;

  /// Conectado = hay una sesión activa o un correo guardado de antes.
  bool get conectado => _usuario != null || _correoGuardado != null;
  String? get correo => _usuario?.email ?? _correoGuardado;

  Future<void> _init() async {
    if (_inicializado) return;
    await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);

    // El resultado del inicio de sesión silencioso llega por este stream.
    // Sus errores son esperables en algunos teléfonos, así que se ignoran.
    GoogleSignIn.instance.authenticationEvents.listen(
      _alEvento,
      onError: (Object _) {},
    );
    _inicializado = true;
  }

  void _alEvento(GoogleSignInAuthenticationEvent evento) {
    if (evento is GoogleSignInAuthenticationEventSignIn) {
      _usuario = evento.user;
      _guardarCorreo(evento.user.email);
    } else if (evento is GoogleSignInAuthenticationEventSignOut) {
      _usuario = null;
    }
  }

  Future<void> _guardarCorreo(String? correo) async {
    _correoGuardado = correo;
    final prefs = await SharedPreferences.getInstance();
    if (correo == null) {
      await prefs.remove(_kCorreo);
    } else {
      await prefs.setString(_kCorreo, correo);
    }
  }

  /// Al abrir la app: recupera el correo guardado e intenta, sin bloquear,
  /// reabrir la sesión en segundo plano.
  Future<void> restaurarSesion() async {
    final prefs = await SharedPreferences.getInstance();
    _correoGuardado = prefs.getString(_kCorreo);
    if (_correoGuardado != null) unawaited(_intentarSilencioso());
  }

  /// Intenta reabrir la sesión sin mostrar pantallas. Devuelve si lo logró.
  Future<bool> _intentarSilencioso() async {
    try {
      await _init();
      final cuenta = await GoogleSignIn.instance
          .attemptLightweightAuthentication();
      _usuario ??= cuenta;

      // Si el resultado llega por el stream, damos un margen corto.
      for (var i = 0; i < 4 && _usuario == null; i++) {
        await Future.delayed(const Duration(milliseconds: 250));
      }
    } catch (e) {
      debugPrint('Google: restauración silenciosa no disponible: $e');
    }
    return _usuario != null;
  }

  Future<void> conectar() async {
    await _init();
    final usuario = await GoogleSignIn.instance.authenticate();
    // Pide el permiso del calendario en este momento (viene de un botón)
    await usuario.authorizationClient.authorizeScopes(_scopes);
    _usuario = usuario;
    await _guardarCorreo(usuario.email);
  }

  Future<void> desconectar() async {
    await _init();
    await GoogleSignIn.instance.signOut();
    _usuario = null;
    await _guardarCorreo(null);
  }

  /// Devuelve la sesión activa. Si no está lista, la restaura en silencio y,
  /// si eso falla y [interactivo] es true, abre una sola vez la selección
  /// de cuenta.
  Future<GoogleSignInAccount> _usuarioListo({required bool interactivo}) async {
    if (_usuario != null) return _usuario!;
    if (await _intentarSilencioso()) return _usuario!;

    if (!interactivo) {
      throw Exception(
        'La sesión de Google no está disponible. '
        'Toca Sincronizar para volver a elegir tu cuenta.',
      );
    }

    final usuario = await GoogleSignIn.instance.authenticate();
    _usuario = usuario;
    await _guardarCorreo(usuario.email);
    return usuario;
  }

  /// Usa interactivo: false para sincronizaciones automáticas (sin pantallas).
  Future<List<Evento>> obtenerEventos(
    DateTime desde,
    DateTime hasta, {
    bool interactivo = true,
  }) async {
    final usuario = await _usuarioListo(interactivo: interactivo);

    final auth =
        await usuario.authorizationClient.authorizationForScopes(_scopes) ??
        await usuario.authorizationClient.authorizeScopes(_scopes);

    final uri = Uri.https(
      'www.googleapis.com',
      '/calendar/v3/calendars/primary/events',
      {
        'timeMin': desde.toUtc().toIso8601String(),
        'timeMax': hasta.toUtc().toIso8601String(),
        'singleEvents': 'true',
        'orderBy': 'startTime',
        'maxResults': '100',
      },
    );

    final respuesta = await http.get(
      uri,
      headers: {'Authorization': 'Bearer ${auth.accessToken}'},
    );

    if (respuesta.statusCode != 200) {
      throw Exception('Google Calendar respondió ${respuesta.statusCode}');
    }

    final items = (jsonDecode(respuesta.body)['items'] as List?) ?? [];
    final eventos = <Evento>[];

    for (final item in items) {
      if (item['status'] == 'cancelled') continue;

      final inicio = _leerFecha(item['start']);
      if (inicio == null) continue;

      eventos.add(
        Evento(
          id: 'google:${item['id']}',
          titulo: (item['summary'] as String?) ?? '(Sin título)',
          descripcion: (item['description'] as String?) ?? '',
          inicio: inicio,
          fin: _leerFecha(item['end']),
          origen: OrigenCalendario.google,
        ),
      );
    }
    return eventos;
  }

  // Los eventos normales traen "dateTime"; los de todo el día traen "date".
  DateTime? _leerFecha(Map<String, dynamic>? campo) {
    if (campo == null) return null;
    if (campo['dateTime'] != null) {
      return DateTime.parse(campo['dateTime']).toLocal();
    }
    if (campo['date'] != null) return DateTime.parse(campo['date']);
    return null;
  }
}

final googleCalendar = GoogleCalendarService();
