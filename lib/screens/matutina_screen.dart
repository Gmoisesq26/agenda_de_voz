import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/ajustes_controller.dart';
import '../controllers/navegacion.dart';
import '../controllers/voz_controller.dart';
import '../services/notificaciones_service.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Agenda matutina')),
      body: ListenableBuilder(
        listenable: ajustes,
        builder: (context, _) {
          final activa = ajustes.matutinaActiva;
          final proxima = notificaciones.proximaMatutina();

          return ListView(
            children: [
              SwitchListTile(
                title: const Text('Activar agenda matutina'),
                subtitle: const Text(
                  'Una alarma con el resumen hablado de tu día',
                ),
                value: activa,
                onChanged: (v) async {
                  ajustes.actualizar(matutinaActiva: v);
                  ajustes.guardar();
                  if (v) {
                    final ok = await notificaciones.pedirPermiso();
                    await notificaciones.pedirPermisoAlarma();
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Activa las notificaciones de la app en los ajustes del teléfono',
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
              ListTile(
                enabled: activa,
                leading: const Icon(Icons.access_time),
                title: const Text('Hora de la alarma'),
                trailing: Text(
                  ajustes.matutinaHoraTexto,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                onTap: activa ? () => _elegirHora(context) : null,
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
                        onSelected: activa
                            ? (sel) => _cambiarDia(i + 1, sel)
                            : null,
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
                      onPressed: () {
                        pestanaActual.value = 1;
                        voz.leer(matutino: true);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.volume_up),
                      label: const Text('Escuchar ahora'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        await notificaciones.probarMatutina();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'La alarma de prueba sonará en 5 segundos. Puedes salir de la app.',
                              ),
                            ),
                          );
                        }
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
                  'Cuando suene la alarma, toca la notificación y la app te '
                  'leerá en voz alta las actividades del día. Las alarmas se '
                  'programan para los próximos 14 días cada vez que abres la '
                  'app.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
