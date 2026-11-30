import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/evento.dart';

class OutlookCalendarService {
  // Id. de aplicación (cliente) del registro en Microsoft Entra
  static const _clientId = '25b33111-2c7a-4e65-9ebc-56b607ad51be';
  static const _redirectUrl =
      'msauth://com.example.agenda_de_voz/CrV5ckDFRZHgUWugLDq18Wui7EU%3D';
  static const _scopes = [
    'openid',
    'profile',
    'offline_access',
    'User.Read',
    'Calendars.Read',
  ];

  static final _config = AuthorizationServiceConfiguration(
    authorizationEndpoint:
        'https://login.microsoftonline.com/consumers/oauth2/v2.0/authorize',
    tokenEndpoint:
        'https://login.microsoftonline.com/consumers/oauth2/v2.0/token',
  );

  static const _kRefresh = 'outlook_refresh_token';
  static const _kCorreo = 'outlook_correo';

  final FlutterAppAuth _appAuth = FlutterAppAuth();
  String? _accessToken;
  DateTime? _expira;
  String? _refreshToken;
  String? _correo;

  bool get conectado => _refreshToken != null;
  String? get correo => _correo;

  /// Recupera la sesión guardada al abrir la app.
  Future<void> restaurarSesion() async {
    final prefs = await SharedPreferences.getInstance();
    _refreshToken = prefs.getString(_kRefresh);
    _correo = prefs.getString(_kCorreo);
  }

  Future<void> conectar() async {
    try {
      final AuthorizationTokenResponse? r = await _appAuth
          .authorizeAndExchangeCode(
            AuthorizationTokenRequest(
              _clientId,
              _redirectUrl,
              serviceConfiguration: _config,
              scopes: _scopes,
              promptValues: ['select_account'],
            ),
          );
      if (r == null || r.accessToken == null) {
        throw Exception('No se obtuvo acceso a Outlook');
      }
      await _guardarTokens(
        r.accessToken,
        r.refreshToken,
        r.accessTokenExpirationDateTime,
      );
      await _cargarPerfil();
    } catch (e, st) {
      debugPrint('Outlook conectar falló: $e');
      debugPrint('$st');
      rethrow;
    }
  }

  Future<void> desconectar() async {
    _accessToken = null;
    _expira = null;
    _refreshToken = null;
    _correo = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRefresh);
    await prefs.remove(_kCorreo);
  }

  Future<void> _guardarTokens(
    String? access,
    String? refresh,
    DateTime? expira,
  ) async {
    _accessToken = access;
    _expira = expira;
    if (refresh != null) _refreshToken = refresh;
    if (_refreshToken != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kRefresh, _refreshToken!);
    }
  }

  /// Devuelve un token vigente; si venció, lo renueva con el refresh token.
  Future<String> _obtenerToken() async {
    final vigente =
        _accessToken != null &&
        _expira != null &&
        _expira!.isAfter(DateTime.now().add(const Duration(minutes: 2)));
    if (vigente) return _accessToken!;

    if (_refreshToken == null) throw Exception('Outlook no está conectado');

    final TokenResponse? r = await _appAuth.token(
      TokenRequest(
        _clientId,
        _redirectUrl,
        serviceConfiguration: _config,
        refreshToken: _refreshToken,
        scopes: _scopes,
      ),
    );
    if (r == null || r.accessToken == null) {
      throw Exception(
        'No se pudo renovar la sesión de Outlook. Vuelve a conectar la cuenta.',
      );
    }
    await _guardarTokens(
      r.accessToken,
      r.refreshToken,
      r.accessTokenExpirationDateTime,
    );
    return _accessToken!;
  }

  Future<void> _cargarPerfil() async {
    try {
      final token = await _obtenerToken();
      final resp = await http.get(
        Uri.parse(
          'https://graph.microsoft.com/v1.0/me?\$select=mail,userPrincipalName',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (resp.statusCode == 200) {
        final datos = jsonDecode(resp.body);
        _correo = (datos['mail'] ?? datos['userPrincipalName']) as String?;
        if (_correo != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kCorreo, _correo!);
        }
      }
    } catch (_) {
      // El correo es solo informativo; si falla, seguimos.
    }
  }

  Future<List<Evento>> obtenerEventos(DateTime desde, DateTime hasta) async {
    final token = await _obtenerToken();
    final headers = {
      'Authorization': 'Bearer $token',
      // Pedimos las horas en UTC para convertirlas nosotros a hora local.
      'Prefer': 'outlook.timezone="UTC"',
    };

    var url = Uri.parse(
      'https://graph.microsoft.com/v1.0/me/calendarView'
      '?startDateTime=${Uri.encodeQueryComponent(desde.toUtc().toIso8601String())}'
      '&endDateTime=${Uri.encodeQueryComponent(hasta.toUtc().toIso8601String())}'
      '&\$top=100'
      '&\$select=id,subject,bodyPreview,start,end,isAllDay,isCancelled',
    );

    final eventos = <Evento>[];

    for (var pagina = 0; pagina < 5; pagina++) {
      final resp = await http.get(url, headers: headers);
      if (resp.statusCode != 200) {
        throw Exception('Outlook respondió ${resp.statusCode}');
      }

      final datos = jsonDecode(resp.body);
      final lista = (datos['value'] as List?) ?? [];

      for (final item in lista) {
        if (item['isCancelled'] == true) continue;

        final todoElDia = item['isAllDay'] == true;
        final inicio = _leerFecha(item['start'], todoElDia);
        if (inicio == null) continue;

        eventos.add(
          Evento(
            id: 'outlook:${item['id']}',
            titulo: (item['subject'] as String?) ?? '(Sin título)',
            descripcion: (item['bodyPreview'] as String?) ?? '',
            inicio: inicio,
            fin: _leerFecha(item['end'], todoElDia),
            origen: OrigenCalendario.outlook,
          ),
        );
      }

      final siguiente = datos['@odata.nextLink'] as String?;
      if (siguiente == null) break;
      url = Uri.parse(siguiente);
    }
    return eventos;
  }

  DateTime? _leerFecha(Map<String, dynamic>? campo, bool todoElDia) {
    final texto = campo?['dateTime'] as String?;
    if (texto == null) return null;
    final limpio = texto.split('.').first; // quita los decimales largos
    // Los eventos de todo el día se toman como fecha local, sin conversión,
    // para que no se corran al día anterior por la zona horaria.
    if (todoElDia) return DateTime.parse(limpio.substring(0, 10));
    return DateTime.parse('${limpio}Z').toLocal();
  }
}

final outlookCalendar = OutlookCalendarService();
