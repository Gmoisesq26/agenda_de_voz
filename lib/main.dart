import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'controllers/agenda_controller.dart';
import 'controllers/voz_controller.dart';
import 'controllers/ajustes_controller.dart';

import 'widgets/home_shell.dart';

import 'screens/alarma_activa_screen.dart';

import 'services/google_calendar_service.dart';
import 'services/outlook_calendar_service.dart';
import 'services/notificaciones_service.dart';
import 'services/alarma_nativa_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

const MethodChannel _canalAlarma = MethodChannel(
  'com.example.agenda_de_voz/alarma',
);

bool _pantallaAlarmaVisible = false;

void _mostrarPantallaAlarma() {
  if (_pantallaAlarmaVisible) return;

  final navigator = navigatorKey.currentState;
  if (navigator == null) return;

  _pantallaAlarmaVisible = true;

  navigator
      .push(
        MaterialPageRoute(
          builder: (context) => AlarmaActivaScreen(
            onDetener: () async {
              await AlarmaNativaService.instance.detenerAlarma();

              if (context.mounted) {
                Navigator.of(context).pop();
              }

              await notificaciones.escucharResumenMatutino();
            },

            onPosponer: () async {
              final correcto = await AlarmaNativaService.instance
                  .posponerAlarma();

              if (correcto) {
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo posponer. Revisa el permiso de alarmas exactas.',
                      ),
                    ),
                  );
                }
              }
            },
          ),
        ),
      )
      .whenComplete(() {
        _pantallaAlarmaVisible = false;
      });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('es_MX');

  await agenda.cargar();
  await ajustes.cargar();

  await notificaciones.inicializar();

  await voz.init();

  await googleCalendar.restaurarSesion();
  await outlookCalendar.restaurarSesion();

  // Escucha las solicitudes de alarma mientras la app está abierta.
  _canalAlarma.setMethodCallHandler((call) async {
    if (call.method == 'mostrarAlarma') {
      _mostrarPantallaAlarma();
    }
  });

  runApp(const AgendaDeVozApp());

  // Comprueba si Android abrió la aplicación por una alarma.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      final pendiente = await _canalAlarma.invokeMethod<bool>(
        'consumirSolicitudAlarma',
      );

      if (pendiente == true) {
        _mostrarPantallaAlarma();
      }
    } on PlatformException catch (e) {
      debugPrint('Error al consultar alarma pendiente: ${e.message}');
    }

    notificaciones.atenderLanzamiento();
  });
}

class AgendaDeVozApp extends StatelessWidget {
  const AgendaDeVozApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Agenda de Voz',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomeShell(),
    );
  }
}
