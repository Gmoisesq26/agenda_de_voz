import 'package:flutter/material.dart';

class AlarmaActivaScreen extends StatelessWidget {
  const AlarmaActivaScreen({
    super.key,
    required this.onDetener,
    required this.onPosponer,
  });

  final Future<void> Function() onDetener;
  final Future<void> Function() onPosponer;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      backgroundColor: tema.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.alarm, size: 110, color: tema.colorScheme.primary),
                const SizedBox(height: 28),

                Text(
                  '¡Buenos días!',
                  style: tema.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 12),

                Text(
                  'Es hora de revisar tu agenda.',
                  style: tema.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 48),

                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: FilledButton.icon(
                    onPressed: onDetener,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text(
                      'DETENER ALARMA',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: OutlinedButton.icon(
                    onPressed: onPosponer,
                    icon: const Icon(Icons.snooze),
                    label: const Text(
                      'POSPONER 5 MINUTOS',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
