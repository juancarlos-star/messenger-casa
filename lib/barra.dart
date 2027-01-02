import 'package:flutter/material.dart';

/// Barra inferior única: Contactos, Chats, Historias y Más.
class BarraMenu extends StatelessWidget {
  final int sel;
  final ValueChanged<int> alTocar;
  const BarraMenu(this.sel, this.alTocar, {super.key});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1316 / 252,
        child: LayoutBuilder(builder: (_, c) {
          final k = c.maxWidth / 1316;
          Widget en(double x, double y, double w, double h, Widget hijo) =>
              Positioned(left: x * k, top: y * k, width: w * k, height: h * k, child: hijo);
          const zonas = [(48.0, 220.0), (418.0, 145.0), (738.0, 190.0), (1108.0, 120.0)];
          return Stack(children: [
            Positioned.fill(child: Image.asset('assets/imagenes/nav_barra.png', fit: BoxFit.fill)),
            for (final (i, z) in zonas.indexed) ...[
              if (i == sel) ...[
                en(z.$1, 30, z.$2, 192, Image.asset('assets/imagenes/nav_$i.png', fit: BoxFit.fill)),
                en(z.$1, 232, z.$2, 10, const ColoredBox(color: Color(0xFF0A68F5))),
              ],
              en(i * 329.0, 0, 329, 252, Semantics(
                  button: true,
                  label: const ['Contactos', 'Chats', 'Historias', 'Más'][i],
                  child: InkWell(onTap: () => alTocar(i)))),
            ],
          ]);
        }),
      );
}
