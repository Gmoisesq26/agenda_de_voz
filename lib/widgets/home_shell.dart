import 'package:flutter/material.dart';

import '../controllers/navegacion.dart';
import '../screens/inicio_screen.dart';
import '../screens/voz_screen.dart';
import '../screens/actividades_screen.dart';
import '../screens/calendarios_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const _pantallas = [
    InicioScreen(),
    VozScreen(),
    ActividadesScreen(),
    CalendariosScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: pestanaActual,
      builder: (context, indice, _) => Scaffold(
        body: _pantallas[indice],
        bottomNavigationBar: NavigationBar(
          selectedIndex: indice,
          onDestinationSelected: (i) => pestanaActual.value = i,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.today), label: 'Inicio'),
            NavigationDestination(
              icon: Icon(Icons.record_voice_over),
              label: 'Voz',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist),
              label: 'Actividades',
            ),
            NavigationDestination(icon: Icon(Icons.sync), label: 'Calendarios'),
          ],
        ),
      ),
    );
  }
}
