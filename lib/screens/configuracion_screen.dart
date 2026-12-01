import 'package:flutter/material.dart';

import '../controllers/ajustes_controller.dart';
import '../controllers/voz_controller.dart';
import '../services/google_calendar_service.dart';
import '../services/outlook_calendar_service.dart';
import '../services/sincronizacion.dart';
import '../services/notificaciones_service.dart';
import 'matutina_screen.dart';

class ConfiguracionScreen extends StatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  bool _cargando = false;

  static const _idiomas = {
    'es-MX': 'Español (México)',
    'es-ES': 'Español (España)',
    'es-US': 'Español (Estados Unidos)',
  };
  static const _opcionesMinutos = [5, 10, 15, 30, 60];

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

  Widget _titulo(String texto) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }

  Widget _cuenta({
    required IconData icono,
    required String nombre,
    required bool conectado,
    required String? correo,
    required Future<void> Function() conectar,
    required Future<void> Function() sincronizar,
    required Future<void> Function() desconectar,
    required String mensajeConexion,
  }) {
    return ListTile(
      leading: Icon(icono),
      title: Text(nombre),
      subtitle: Text(
        conectado
            ? 'Conectado${correo != null ? ': $correo' : ''}'
            : 'No conectado',
      ),
      trailing: conectado
          ? PopupMenuButton<String>(
              enabled: !_cargando,
              onSelected: (opcion) {
                if (opcion == 'sync') {
                  _ejecutar(sincronizar, 'Eventos actualizados');
                } else {
                  _ejecutar(desconectar, 'Cuenta desconectada');
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'sync', child: Text('Sincronizar')),
                PopupMenuItem(value: 'off', child: Text('Desconectar')),
              ],
            )
          : TextButton(
              onPressed: _cargando
                  ? null
                  : () => _ejecutar(() async {
                      await conectar();
                      await sincronizar();
                    }, mensajeConexion),
              child: const Text('Conectar'),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListenableBuilder(
        listenable: ajustes,
        builder: (context, _) => ListView(
          children: [
            if (_cargando) const LinearProgressIndicator(),

            // ---------- Cuentas ----------
            _titulo('Cuentas conectadas'),
            _cuenta(
              icono: Icons.event,
              nombre: 'Google Calendar',
              conectado: googleCalendar.conectado,
              correo: googleCalendar.correo,
              conectar: googleCalendar.conectar,
              sincronizar: sincronizarGoogle,
              desconectar: desconectarGoogle,
              mensajeConexion: 'Google Calendar conectado',
            ),
            _cuenta(
              icono: Icons.mail_outline,
              nombre: 'Outlook / Microsoft 365',
              conectado: outlookCalendar.conectado,
              correo: outlookCalendar.correo,
              conectar: outlookCalendar.conectar,
              sincronizar: sincronizarOutlook,
              desconectar: desconectarOutlook,
              mensajeConexion: 'Outlook conectado',
            ),

            // ---------- Voz ----------
            _titulo('Voz'),
            ListTile(
              title: const Text('Idioma'),
              trailing: DropdownButton<String>(
                value: ajustes.idioma,
                items: _idiomas.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (valor) {
                  if (valor == null) return;
                  ajustes.actualizar(idioma: valor);
                  ajustes.guardar();
                },
              ),
            ),
            ListTile(
              title: const Text('Velocidad'),
              subtitle: Slider(
                value: ajustes.velocidad,
                min: 0.2,
                max: 0.8,
                divisions: 12,
                label: ajustes.velocidad.toStringAsFixed(2),
                onChanged: (v) => ajustes.actualizar(velocidad: v),
                onChangeEnd: (_) => ajustes.guardar(),
              ),
            ),
            ListTile(
              title: const Text('Tono'),
              subtitle: Slider(
                value: ajustes.tono,
                min: 0.5,
                max: 2.0,
                divisions: 15,
                label: ajustes.tono.toStringAsFixed(1),
                onChanged: (v) => ajustes.actualizar(tono: v),
                onChangeEnd: (_) => ajustes.guardar(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: voz.probar,
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Probar voz'),
                ),
              ),
            ),

            // ---------- Notificaciones ----------
            _titulo('Notificaciones'),
            SwitchListTile(
              title: const Text('Recordatorios de actividades'),
              value: ajustes.notificaciones,
              onChanged: (v) async {
                ajustes.actualizar(notificaciones: v);
                ajustes.guardar();
                if (v) {
                  final ok = await notificaciones.pedirPermiso();
                  if (!ok && mounted) {
                    _mensaje(
                      'Activa las notificaciones de la app en los ajustes del teléfono',
                    );
                  }
                }
              },
            ),
            _titulo('Agenda matutina'),
            ListTile(
              leading: const Icon(Icons.wb_sunny_outlined),
              title: const Text('Alarma con resumen hablado'),
              subtitle: Text(
                ajustes.matutinaActiva
                    ? 'Activa · ${ajustes.matutinaHoraTexto}'
                    : 'Desactivada',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MatutinaScreen()),
              ),
            ),
            ListTile(
              title: const Text('Avisar antes de'),
              enabled: ajustes.notificaciones,
              trailing: DropdownButton<int>(
                value: ajustes.minutosAntes,
                items: _opcionesMinutos
                    .map(
                      (m) => DropdownMenuItem(value: m, child: Text('$m min')),
                    )
                    .toList(),
                onChanged: ajustes.notificaciones
                    ? (valor) {
                        if (valor == null) return;
                        ajustes.actualizar(minutosAntes: valor);
                        ajustes.guardar();
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: () async {
                    await notificaciones.probar();
                    if (mounted) {
                      _mensaje(
                        'Llegará en unos 5 segundos. Puedes salir de la app.',
                      );
                    }
                  },
                  icon: const Icon(Icons.notifications_active),
                  label: const Text('Probar notificación'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
