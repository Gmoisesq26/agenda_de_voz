import '../controllers/agenda_controller.dart';
import '../models/evento.dart';
import 'google_calendar_service.dart';
import 'outlook_calendar_service.dart';

(DateTime, DateTime) _rango() {
  final ahora = DateTime.now();
  final inicio = DateTime(ahora.year, ahora.month, ahora.day);
  return (inicio, inicio.add(const Duration(days: 30)));
}

Future<void> sincronizarGoogle({bool interactivo = true}) async {
  final (desde, hasta) = _rango();
  final eventos = await googleCalendar.obtenerEventos(
    desde,
    hasta,
    interactivo: interactivo,
  );
  await agenda.reemplazarEventosDe(OrigenCalendario.google, eventos);
}

Future<void> sincronizarOutlook() async {
  final (desde, hasta) = _rango();
  final eventos = await outlookCalendar.obtenerEventos(desde, hasta);
  await agenda.reemplazarEventosDe(OrigenCalendario.outlook, eventos);
}

Future<void> desconectarGoogle() async {
  await googleCalendar.desconectar();
  await agenda.reemplazarEventosDe(OrigenCalendario.google, []);
}

Future<void> desconectarOutlook() async {
  await outlookCalendar.desconectar();
  await agenda.reemplazarEventosDe(OrigenCalendario.outlook, []);
}
