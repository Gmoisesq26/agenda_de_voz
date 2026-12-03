import 'dart:math' as math;

import 'package:flutter/material.dart';

class OndasVoz extends StatefulWidget {
  /// true mientras la voz está sonando.
  final bool activo;
  final double tamano;

  const OndasVoz({super.key, required this.activo, this.tamano = 240});

  @override
  State<OndasVoz> createState() => _OndasVozState();
}

class _OndasVozState extends State<OndasVoz>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fase;

  @override
  void initState() {
    super.initState();
    _fase = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.activo) _fase.repeat();
  }

  @override
  void didUpdateWidget(OndasVoz anterior) {
    super.didUpdateWidget(anterior);
    if (widget.activo && !_fase.isAnimating) {
      _fase.repeat();
    } else if (!widget.activo && _fase.isAnimating) {
      _fase.stop(); // las ondas se desvanecen mientras 'intensidad' baja a 0
    }
  }

  @override
  void dispose() {
    _fase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final radioCentro = widget.tamano * 0.23;

    return Semantics(
      label: widget.activo ? 'Leyendo tu agenda' : 'Asistente de voz',
      child: SizedBox(
        width: widget.tamano,
        height: widget.tamano,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: widget.activo ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 500),
          builder: (context, intensidad, _) {
            return AnimatedBuilder(
              animation: _fase,
              builder: (context, _) {
                final latido =
                    1 +
                    0.05 * intensidad * math.sin(_fase.value * 2 * math.pi * 2);

                return CustomPaint(
                  painter: _OndasPainter(
                    fase: _fase.value,
                    intensidad: intensidad,
                    color: colores.primary,
                    radioBase: radioCentro,
                  ),
                  child: Center(
                    child: Transform.scale(
                      scale: latido,
                      child: Container(
                        width: radioCentro * 2,
                        height: radioCentro * 2,
                        decoration: BoxDecoration(
                          color: colores.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.graphic_eq,
                          size: radioCentro,
                          color: colores.onPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _OndasPainter extends CustomPainter {
  final double fase;
  final double intensidad;
  final Color color;
  final double radioBase;

  _OndasPainter({
    required this.fase,
    required this.intensidad,
    required this.color,
    required this.radioBase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final radioMax = size.width / 2;

    for (var i = 0; i < 3; i++) {
      final t = (fase + i / 3) % 1.0; // progreso de cada onda (0 a 1)
      final radio =
          radioBase + (radioMax - radioBase) * Curves.easeOut.transform(t);
      final opacidad = (1 - t) * intensidad;

      final relleno = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: opacidad * 0.18);
      final borde = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color.withValues(alpha: opacidad * 0.55);

      canvas.drawCircle(centro, radio, relleno);
      canvas.drawCircle(centro, radio, borde);
    }
  }

  @override
  bool shouldRepaint(_OndasPainter anterior) =>
      anterior.fase != fase ||
      anterior.intensidad != intensidad ||
      anterior.color != color;
}
