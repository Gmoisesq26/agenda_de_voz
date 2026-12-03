import 'package:flutter/material.dart';

import '../controllers/agenda_controller.dart';
import '../models/evento.dart';
import '../services/google_calendar_service.dart';
import '../services/outlook_calendar_service.dart';

class CalendariosScreen extends StatefulWidget {
  const CalendariosScreen({super.key});

  @override
  State<CalendariosScreen> createState() => _CalendariosScreenState();
}

class _CalendariosScreenState extends State<CalendariosScreen> {
  bool _cargando = false;

  void _mensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _ejecutar(Future<void> Function() accion, String exito) async {
    setState(() => _cargando = true);
    try {
      await accion();
      if (mounted) _mensaje(exito);
    } catch (e) {
      if (mounted) _mensaje('Error: $e');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  // Rango a sincronizar: desde hoy hasta 30 días adelante.
  (DateTime, DateTime) _rango() {
    final ahora = DateTime.now();
    final inicio = DateTime(ahora.year, ahora.month, ahora.day);
    return (inicio, inicio.add(const Duration(days: 30)));
  }

  Future<void> _sincronizarGoogle() async {
    final (desde, hasta) = _rango();
    final eventos = await googleCalendar.obtenerEventos(desde, hasta);
    await agenda.reemplazarEventosDe(OrigenCalendario.google, eventos);
  }

  Future<void> _sincronizarOutlook() async {
    final (desde, hasta) = _rango();
    final eventos = await outlookCalendar.obtenerEventos(desde, hasta);
    await agenda.reemplazarEventosDe(OrigenCalendario.outlook, eventos);
  }

  Widget _tarjeta({
    required IconData icono,
    required String nombre,
    required bool conectado,
    required String? correo,
    required Future<void> Function() conectar,
    required Future<void> Function() sincronizar,
    required Future<void> Function() desconectar,
    required String mensajeConexion,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icono, size: 32),
              title: Text(nombre),
              subtitle: Text(
                conectado
                    ? 'Conectado${correo != null ? ': $correo' : ''}'
                    : 'No conectado',
              ),
            ),
            if (!conectado)
              FilledButton.icon(
                onPressed: _cargando
                    ? null
                    : () => _ejecutar(() async {
                        await conectar();
                        await sincronizar();
                      }, mensajeConexion),
                icon: const Icon(Icons.link),
                label: const Text('Conectar'),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _cargando
                        ? null
                        : () => _ejecutar(sincronizar, 'Eventos actualizados'),
                    icon: const Icon(Icons.sync),
                    label: const Text('Sincronizar'),
                  ),
                  OutlinedButton(
                    onPressed: _cargando
                        ? null
                        : () => _ejecutar(desconectar, 'Cuenta desconectada'),
                    child: const Text('Desconectar'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Calendarios')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_cargando) const LinearProgressIndicator(),
          _tarjeta(
            icono: Icons.event,
            nombre: 'Google Calendar',
            conectado: googleCalendar.conectado,
            correo: googleCalendar.correo,
            conectar: googleCalendar.conectar,
            sincronizar: _sincronizarGoogle,
            desconectar: () async {
              await googleCalendar.desconectar();
              await agenda.reemplazarEventosDe(OrigenCalendario.google, []);
            },
            mensajeConexion: 'Google Calendar conectado',
          ),
          _tarjeta(
            icono: Icons.mail_outline,
            nombre: 'Outlook / Microsoft 365',
            conectado: outlookCalendar.conectado,
            correo: outlookCalendar.correo,
            conectar: outlookCalendar.conectar,
            sincronizar: _sincronizarOutlook,
            desconectar: () async {
              await outlookCalendar.desconectar();
              await agenda.reemplazarEventosDe(OrigenCalendario.outlook, []);
            },
            mensajeConexion: 'Outlook conectado',
          ),
        ],
      ),
    );
  }
}
