import 'package:flutter/material.dart';

import '../controllers/navegacion.dart';
import '../screens/inicio_screen.dart';
import '../screens/voz_screen.dart';
import '../screens/actividades_screen.dart';
import '../screens/calendarios_screen.dart';
import '../screens/matutina_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  // El orden debe coincidir con los destinos de la barra.
  // 0 Inicio, 1 Voz, 2 Actividades, 3 Calendarios, 4 Agenda matutina
  static const _pantallas = [
    InicioScreen(),
    VozScreen(),
    ActividadesScreen(),
    CalendariosScreen(),
    MatutinaScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: pestanaActual,
      builder: (context, indice, _) => Scaffold(
        body: _pantallas[indice],
        bottomNavigationBar: NavigationBar(
          selectedIndex: indice,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          onDestinationSelected: (i) => pestanaActual.value = i,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today),
              label: 'Inicio',
              tooltip: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.record_voice_over),
              label: 'Voz',
              tooltip: 'Asistente de voz',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist),
              label: 'Actividades',
              tooltip: 'Actividades',
            ),
            NavigationDestination(
              icon: Icon(Icons.sync),
              label: 'Calendarios',
              tooltip: 'Calendarios',
            ),
            NavigationDestination(
              icon: Icon(Icons.alarm),
              label: 'Alarma',
              tooltip: 'Agenda matutina',
            ),
          ],
        ),
      ),
    );
  }
}
