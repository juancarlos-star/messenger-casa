import 'package:flutter/material.dart';

/// Menú "Más opciones": la imagen completa con zonas pulsables encima.
Future<String?> abrirMenuMas(BuildContext context, double abajo) => showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar menú',
      barrierColor: Colors.black26,
      pageBuilder: (d, _, __) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, abajo),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AspectRatio(
              aspectRatio: 984 / 1125,
              child: Material(
                type: MaterialType.transparency,
                child: LayoutBuilder(builder: (_, c) {
                  final k = c.maxWidth / 984;
                  Widget zona(double x, double y, double w, double h, String nombre, String? valor) => Positioned(
                        left: x * k,
                        top: y * k,
                        width: w * k,
                        height: h * k,
                        child: Semantics(
                          button: true,
                          label: nombre,
                          child: InkWell(borderRadius: BorderRadius.circular(28 * k), onTap: () => Navigator.pop(d, valor)),
                        ),
                      );
                  return Stack(children: [
                    Positioned.fill(child: Image.asset('assets/imagenes/menu_mas.png', fit: BoxFit.fill)),
                    zona(868, 24, 90, 90, 'Cerrar', null),
                    for (final (i, o) in const [
                      ('foto', 'Cambiar mi foto'),
                      ('avisos', 'Estado de las notificaciones'),
                      ('album', 'Álbum familiar'),
                      ('casa', 'Notas y más funciones'),
                      ('candado', 'Bloqueo con huella o PIN'),
                      ('salir', 'Cerrar sesión'),
                    ].indexed)
                      zona(34, 198 + i * 151.4, 920, 132, o.$2, o.$1),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ),
    );
