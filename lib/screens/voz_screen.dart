import 'package:flutter/material.dart';

import '../controllers/agenda_controller.dart';
import '../controllers/voz_controller.dart';
import '../widgets/ondas_voz.dart';

class VozScreen extends StatelessWidget {
  const VozScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Asistente de voz')),
      body: ListenableBuilder(
        listenable: Listenable.merge([voz, agenda]),
        builder: (context, _) {
          final estado = voz.estado;
          final leyendo = estado == EstadoVoz.leyendo;
          final detenido = estado == EstadoVoz.detenido;
          final total = agenda.deHoy.length;

          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  total == 0
                      ? 'No hay actividades para hoy'
                      : 'Hoy tienes $total ${total == 1 ? 'actividad' : 'actividades'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),

                // Ondas que se mueven cuando suena la voz
                Expanded(
                  child: Center(child: OndasVoz(activo: leyendo)),
                ),

                // Texto que se está leyendo
                SizedBox(
                  height: 96,
                  child: Center(
                    child: Text(
                      detenido
                          ? 'Toca ▶ para escuchar tu agenda'
                          : voz.fraseActual,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),

                // Barra de progreso
                LinearProgressIndicator(
                  value: detenido ? 0 : voz.progreso,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
                const SizedBox(height: 24),

                // Controles tipo reproductor
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: 'Repetir',
                      iconSize: 28,
                      icon: const Icon(Icons.replay),
                      onPressed: voz.repetir,
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Actividad anterior',
                      iconSize: 32,
                      icon: const Icon(Icons.skip_previous),
                      onPressed: detenido ? null : voz.anterior,
                    ),
                    IconButton.filled(
                      tooltip: leyendo ? 'Pausar' : 'Reproducir',
                      iconSize: 44,
                      style: IconButton.styleFrom(
                        padding: const EdgeInsets.all(14),
                      ),
                      icon: Icon(leyendo ? Icons.pause : Icons.play_arrow),
                      onPressed: () {
                        if (detenido) {
                          voz.leer();
                        } else if (leyendo) {
                          voz.pausar();
                        } else {
                          voz.reanudar();
                        }
                      },
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Siguiente actividad',
                      iconSize: 32,
                      icon: const Icon(Icons.skip_next),
                      onPressed: detenido ? null : voz.siguiente,
                    ),
                    IconButton(
                      tooltip: 'Detener',
                      iconSize: 28,
                      icon: const Icon(Icons.stop),
                      onPressed: detenido ? null : voz.detener,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }
}
