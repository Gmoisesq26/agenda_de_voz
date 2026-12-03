import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/ajustes_controller.dart';
import '../services/notificaciones_service.dart';
import '../services/alarma_nativa_service.dart';

class MatutinaScreen extends StatelessWidget {
  const MatutinaScreen({super.key});

  static const _nombresDias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  Future<void> _elegirHora(BuildContext context) async {
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: ajustes.matutinaHora,
        minute: ajustes.matutinaMinuto,
      ),
    );
    if (hora == null) return;
    ajustes.actualizar(matutinaHora: hora.hour, matutinaMinuto: hora.minute);
    ajustes.guardar();
  }

  void _cambiarDia(int dia, bool seleccionado) {
    final dias = {...ajustes.matutinaDias};
    if (seleccionado) {
      dias.add(dia);
    } else {
      dias.remove(dia);
    }
    ajustes.actualizar(matutinaDias: dias);
    ajustes.guardar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Agenda matutina')),
      body: ListenableBuilder(
        listenable: ajustes,
        builder: (context, _) {
          final activa = ajustes.matutinaActiva;
          final proxima = notificaciones.proximaMatutina();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hora grande
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _elegirHora(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Text(
                          ajustes.matutinaHoraTexto,
                          style: tema.textTheme.displayLarge?.copyWith(
                            color: activa
                                ? tema.colorScheme.primary
                                : tema.disabledColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          activa ? 'Toca para cambiar la hora' : 'Alarma desactivada · toca para cambiar la hora',
                          style: tema.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SwitchListTile(
                title: const Text('Activar agenda matutina'),
                subtitle: const Text(
                  'Una alarma con el resumen hablado de tu día',
                ),
                value: activa,
                onChanged: (v) async {
                  if (!v) {
                    ajustes.actualizar(matutinaActiva: false);
                    ajustes.guardar();
                    await notificaciones.reprogramar();
                    return;
                  }

                  // Primero solicita permiso para mostrar notificaciones.
                  final notificacionesPermitidas = await notificaciones
                      .pedirPermiso();

                  if (!notificacionesPermitidas) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Activa las notificaciones de Agenda de Voz en los ajustes.',
                          ),
                        ),
                      );
                    }
                    return;
                  }

                  // Comprueba el permiso de alarmas exactas.
                  final servicio = AlarmaNativaService.instance;

                  var permisoExacto = await servicio.puedeProgramarExactas();

                  if (!permisoExacto) {
                    await servicio.solicitarPermisoAlarmas();

                    permisoExacto = await servicio.puedeProgramarExactas();
                  }

                  if (!permisoExacto) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Concede el permiso de alarmas exactas y vuelve a activar la agenda matutina.',
                          ),
                          duration: Duration(seconds: 5),
                        ),
                      );
                    }
                    return;
                  }

                  await notificaciones.pedirPermisoAlarma();

                  ajustes.actualizar(matutinaActiva: true);
                  ajustes.guardar();

                  await notificaciones.reprogramar();

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Agenda matutina activada correctamente.',
                        ),
                      ),
                    );
                  }
                },
              ),

              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('Días'),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < 7; i++)
                      FilterChip(
                        label: Text(_nombresDias[i]),
                        selected: ajustes.matutinaDias.contains(i + 1),
                        onSelected: (sel) => _cambiarDia(i + 1, sel),
                      ),
                  ],
                ),
              ),

              if (proxima != null)
                ListTile(
                  leading: const Icon(Icons.alarm),
                  title: const Text('Próxima alarma'),
                  subtitle: Text(
                    DateFormat(
                      "EEEE d 'de' MMMM, HH:mm",
                      'es_MX',
                    ).format(proxima),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => notificaciones.escucharResumenMatutino(),
                      icon: const Icon(Icons.volume_up),
                      label: const Text('Escuchar ahora'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final correcto = await notificaciones.probarMatutina();

                        if (!context.mounted) return;

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              correcto
                                  ? 'La alarma sonará en 5 segundos. Puedes salir de la app.'
                                  : 'No se pudo programar. Revisa los permisos de notificaciones y alarmas exactas.',
                            ),
                            duration: const Duration(seconds: 5),
                          ),
                        );
                      },
                      icon: const Icon(Icons.alarm_add),
                      label: const Text('Probar alarma'),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Cuando suene la alarma, la app sincroniza tus calendarios y te '
                  'lee en voz alta las actividades del día. Las alarmas se '
                  'programan para los próximos 14 días cada vez que abres la '
                  'app.',
                  style: tema.textTheme.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
