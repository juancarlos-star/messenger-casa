import 'package:flutter/material.dart';

// Dibujos propios en el estilo del antiguo Messenger (no usan imágenes ni logotipos de terceros).

/// Muñequito de estado: verde conectado, rojo ocupado (con reloj), naranja ausente, gris desconectado.
class MunecoWlm extends StatelessWidget {
  final String estado;
  final double tam;
  const MunecoWlm(this.estado, {this.tam = 22, super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: tam, height: tam, child: CustomPaint(painter: _PMuneco(estado)));
}

class _PMuneco extends CustomPainter {
  final String estado;
  _PMuneco(this.estado);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    late Color claro, oscuro;
    switch (estado) {
      case 'available':
        claro = const Color(0xFFBDEE92);
        oscuro = const Color(0xFF3E9F1C);
        break;
      case 'busy':
        claro = const Color(0xFFF6A89F);
        oscuro = const Color(0xFFC62E29);
        break;
      case 'away':
        claro = const Color(0xFFFBDB8E);
        oscuro = const Color(0xFFE39712);
        break;
      case 'azul':
        claro = const Color(0xFFA9D2F6);
        oscuro = const Color(0xFF2F72BC);
        break;
      default:
        claro = const Color(0xFFDADFE4);
        oscuro = const Color(0xFF8A95A0);
    }
    final borde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..color = Color.lerp(oscuro, Colors.black, .25)!;

    // cuerpo
    final cuerpo = RRect.fromLTRBAndCorners(w * .12, h * .5, w * .88, h * .96,
        topLeft: Radius.circular(w * .32),
        topRight: Radius.circular(w * .32),
        bottomLeft: Radius.circular(w * .08),
        bottomRight: Radius.circular(w * .08));
    c.drawRRect(
        cuerpo,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [claro, oscuro])
              .createShader(Rect.fromLTWH(0, h * .5, w, h * .46)));
    c.drawRRect(cuerpo, borde);

    // cabeza
    final centro = Offset(w * .5, h * .28);
    final r = w * .2;
    c.drawCircle(
        centro,
        r,
        Paint()
          ..shader = RadialGradient(
                  center: const Alignment(-.35, -.4),
                  radius: 1,
                  colors: [Colors.white, claro, oscuro],
                  stops: const [0, .45, 1])
              .createShader(Rect.fromCircle(center: centro, radius: r)));
    c.drawCircle(centro, r, borde);

    // reloj (solo ocupado)
    if (estado == 'busy') {
      final rc = Offset(w * .76, h * .74);
      final rr = w * .24;
      c.drawCircle(rc, rr, Paint()..color = Colors.white);
      c.drawCircle(
          rc,
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .06
            ..color = const Color(0xFF4A5663));
      final mano = Paint()
        ..strokeWidth = w * .05
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF4A5663);
      c.drawLine(rc, Offset(rc.dx, rc.dy - rr * .6), mano);
      c.drawLine(rc, Offset(rc.dx + rr * .5, rc.dy), mano);
    }
  }

  @override
  bool shouldRepaint(covariant _PMuneco old) => old.estado != estado;
}

/// Dos muñequitos juntos (azul y verde), como icono de contactos.
class MunecoPar extends StatelessWidget {
  final double tam;
  const MunecoPar({this.tam = 24, super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tam * 1.55,
        height: tam,
        child: Stack(children: [
          Positioned(left: 0, child: MunecoWlm('azul', tam: tam)),
          Positioned(left: tam * .55, child: MunecoWlm('available', tam: tam)),
        ]),
      );
}

/// Sobre de correo (mensajes sin leer).
class SobreWlm extends StatelessWidget {
  const SobreWlm({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 24, height: 17, child: CustomPaint(painter: _PSobre()));
}

class _PSobre extends CustomPainter {
  const _PSobre();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(1, 1, w - 2, h - 2), const Radius.circular(2));
    c.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFCFE2F4)])
              .createShader(Rect.fromLTWH(0, 0, w, h)));
    final linea = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF5F8DBF);
    c.drawRRect(r, linea);
    final solapa = Path()
      ..moveTo(2, 2.5)
      ..lineTo(w / 2, h * .58)
      ..lineTo(w - 2, 2.5);
    c.drawPath(solapa, linea);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Silueta de cristal para la foto por defecto (se dibuja sobre un fondo azul).
class SiluetaWlm extends StatelessWidget {
  const SiluetaWlm({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(painter: _PSilueta(), size: Size.infinite);
}

class _PSilueta extends CustomPainter {
  const _PSilueta();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final cuerpo = Path()
      ..moveTo(w * .1, h)
      ..quadraticBezierTo(w * .1, h * .62, w * .5, h * .62)
      ..quadraticBezierTo(w * .9, h * .62, w * .9, h)
      ..close();
    c.drawPath(
        cuerpo,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFC9E5FA), Color(0xFF5E9CD6)])
              .createShader(Rect.fromLTWH(0, h * .6, w, h * .4)));
    final centro = Offset(w * .5, h * .36);
    final r = w * .21;
    c.drawCircle(
        centro,
        r,
        Paint()
          ..shader = const RadialGradient(
                  center: Alignment(-.3, -.4),
                  radius: 1,
                  colors: [Color(0xFFF0F8FF), Color(0xFF86BCEB), Color(0xFF3F7FC1)],
                  stops: [0, .55, 1])
              .createShader(Rect.fromCircle(center: centro, radius: r)));
    c.drawCircle(
        centro,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .012
          ..color = const Color(0x77FFFFFF));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Barra de título azul, como la ventana del Messenger de escritorio.
class BarraWlm extends StatelessWidget {
  final String titulo;
  final List<Widget> acciones;
  final Widget? atras;
  const BarraWlm(this.titulo, {this.acciones = const [], this.atras, super.key});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF4A86C4), Color(0xFF235A9C), Color(0xFF173F73)],
              stops: [0, .5, 1]),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 46,
            child: Row(children: [
              const SizedBox(width: 6),
              atras ?? const Padding(padding: EdgeInsets.only(left: 6, right: 4), child: MunecoPar(tam: 22)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        shadows: [Shadow(color: Color(0x88000000), blurRadius: 2, offset: Offset(0, 1))])),
              ),
              ...acciones,
            ]),
          ),
        ),
      );
}
