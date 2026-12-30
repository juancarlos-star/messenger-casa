import 'package:flutter/material.dart';

// Menús "Messenger Plus!": una imagen de fondo (con la cabecera y los iconos ya
// dibujados) y encima los textos y las zonas que se pueden pulsar.
// Todas las medidas son píxeles de la imagen de fondo.

class FilaPlus {
  final String valor, titulo;
  final String? ayuda;
  final double desde, hasta; // borde superior e inferior de la fila
  const FilaPlus(this.valor, this.titulo, this.desde, this.hasta, [this.ayuda]);
}

class MenuPlus {
  final String fondo;
  final double ancho, alto; // tamaño de la imagen
  final double fraccion; // parte del ancho de la pantalla que ocupa el menú
  final double texto; // donde empiezan los textos (a la derecha de los iconos)
  final Offset cerrar; // centro de la X
  final List<FilaPlus> filas;
  const MenuPlus(this.fondo, this.ancho, this.alto, this.fraccion, this.texto, this.cerrar, this.filas);
}

const menuContactos = MenuPlus('assets/imagenes/fondo_menu_contactos.png', 776, 1224, .68, 156, Offset(720, 56), [
  FilaPlus('foto', 'Cambiar mi foto', 218, 355),
  FilaPlus('avisos', 'Estado de las notificaciones', 371, 535),
  FilaPlus('album', 'Álbum familiar', 537, 701),
  FilaPlus('casa', 'Notas y más funciones', 703, 868),
  FilaPlus('candado', 'Bloqueo con huella o PIN', 870, 1035),
  FilaPlus('salir', 'Cerrar sesión', 1037, 1200),
]);

const menuOpcionesChat = MenuPlus('assets/imagenes/fondo_menu_chat.png', 973, 1024, .82, 143, Offset(918, 46), [
  FilaPlus('buscar', 'Buscar en el chat', 92, 229),
  FilaPlus('fijados', 'Mensajes fijados', 231, 371),
  FilaPlus('temporales', 'Mensajes temporales', 373, 513),
  FilaPlus('ubicacion', 'Compartir ubicación', 515, 655),
  FilaPlus('encuesta', 'Crear encuesta', 657, 797),
  FilaPlus('ayuda', 'Responder, reaccionar, editar...', 800, 995, 'Mantén pulsado un mensaje'),
]);

// Abre el menú arriba a la derecha y devuelve la opción elegida (o null).
Future<String?> abrirMenuPlus(BuildContext context, MenuPlus m, {double? abajo}) => showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar menú',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      transitionBuilder: (_, a, __, hijo) => FadeTransition(opacity: a, child: hijo),
      pageBuilder: (c, _, __) {
        final mq = MediaQuery.of(c);
        final arriba = mq.padding.top + 4;
        var w = mq.size.width * m.fraccion;
        if (w > 420) w = 420; // tabletas
        final maxAlto = mq.size.height - arriba - (abajo ?? 0) - mq.padding.bottom - 8;
        if (w * m.alto / m.ancho > maxAlto) w = maxAlto * m.ancho / m.alto; // pantalla apaisada
        return Stack(children: [
          Positioned(
            top: abajo == null ? arriba : null,
            bottom: abajo == null ? null : abajo + (mq.viewPadding.bottom > 30 ? mq.viewPadding.bottom : 0),
            right: 6,
            width: w,
            height: w * m.alto / m.ancho,
            child: FittedBox(
              child: SizedBox(width: m.ancho, height: m.alto, child: _contenido(c, m)),
            ),
          ),
        ]);
      },
    );

Widget _contenido(BuildContext c, MenuPlus m) => Material(
      type: MaterialType.transparency,
      child: Stack(children: [
        Positioned.fill(child: Image.asset(m.fondo, fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
        for (final f in m.filas)
          Positioned(
            left: 24,
            right: 24,
            top: f.desde,
            height: f.hasta - f.desde,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.pop(c, f.valor),
              child: Padding(
                padding: EdgeInsets.only(left: m.texto - 24, right: 8),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _linea(f.titulo, 42, const Color(0xFF12243A)),
                  if (f.ayuda != null) _linea(f.ayuda!, 36, const Color(0xFF55677A)),
                ]),
              ),
            ),
          ),
        Positioned(
          left: m.cerrar.dx - 45,
          top: m.cerrar.dy - 45,
          width: 90,
          height: 90,
          child: Semantics(
            button: true,
            label: 'Cerrar menú',
            child: InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(c)),
          ),
        ),
      ]),
    );

// El tamaño de letra del sistema no se aplica: el texto debe encajar en el dibujo.
Widget _linea(String t, double tam, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(t, maxLines: 1, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: tam, color: color)),
    );
