import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'main.dart';

// Escritura a mano / dibujo con el dedo.

class _Trazo {
  final List<Offset> puntos;
  final Color color;
  final double grosor;
  _Trazo(this.puntos, this.color, this.grosor);
}

void _pintarTrazos(Canvas c, List<_Trazo> trazos) {
  for (final t in trazos) {
    final pts = t.puntos;
    if (pts.isEmpty) continue;
    if (pts.length == 1) {
      c.drawCircle(pts.first, t.grosor / 2, Paint()..color = t.color);
      continue;
    }
    final linea = Paint()
      ..color = t.color
      ..strokeWidth = t.grosor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final ruta = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final medio = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      ruta.quadraticBezierTo(pts[i].dx, pts[i].dy, medio.dx, medio.dy);
    }
    ruta.lineTo(pts.last.dx, pts.last.dy);
    c.drawPath(ruta, linea);
  }
}

class _Pintor extends CustomPainter {
  final List<_Trazo> trazos;
  _Pintor(this.trazos);

  @override
  void paint(Canvas c, Size s) => _pintarTrazos(c, trazos);

  @override
  bool shouldRepaint(covariant _Pintor old) => true;
}

/// Pantalla para dibujar o escribir con el dedo. Al adjuntar devuelve la ruta de un PNG.
class PantallaDibujo extends StatefulWidget {
  const PantallaDibujo({super.key});
  @override
  State<PantallaDibujo> createState() => _PantallaDibujo();
}

class _PantallaDibujo extends State<PantallaDibujo> {
  static const colores = [
    Color(0xFF000000),
    Color(0xFF1F5FA8),
    Color(0xFFD9382C),
    Color(0xFF3DAA3A),
    Color(0xFFF2A20D),
    Color(0xFF8E44AD),
  ];

  final trazos = <_Trazo>[];
  Color color = colores[0];
  double grosor = 4;
  bool goma = false, guardando = false;
  Size lienzo = Size.zero;
  int? puntero;

  void abajo(PointerDownEvent e) {
    if (puntero != null) return;
    puntero = e.pointer;
    setState(() => trazos.add(_Trazo([e.localPosition], goma ? Colors.white : color, goma ? grosor * 3 : grosor)));
  }

  void mover(PointerMoveEvent e) {
    if (e.pointer != puntero || trazos.isEmpty) return;
    setState(() => trazos.last.puntos.add(e.localPosition));
  }

  void arriba(PointerEvent e) {
    if (e.pointer == puntero) puntero = null;
  }

  void deshacer() {
    if (trazos.isNotEmpty) setState(() => trazos.removeLast());
  }

  Future<void> borrarTodo() async {
    if (trazos.isEmpty) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar todo el dibujo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (si == true && mounted) setState(() => trazos.clear());
  }

  Future<void> adjuntar() async {
    if (trazos.isEmpty) {
      aviso(context, 'Dibuja o escribe algo primero.');
      return;
    }
    setState(() => guardando = true);
    try {
      // Se recorta alrededor de lo dibujado para no enviar un lienzo vacío
      var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
      var maxGrosor = 1.0;
      for (final t in trazos) {
        maxGrosor = math.max(maxGrosor, t.grosor);
        for (final p in t.puntos) {
          minX = math.min(minX, p.dx);
          minY = math.min(minY, p.dy);
          maxX = math.max(maxX, p.dx);
          maxY = math.max(maxY, p.dy);
        }
      }
      var caja = Rect.fromLTRB(minX, minY, maxX, maxY).inflate(maxGrosor / 2 + 14);
      caja = caja.intersect(Rect.fromLTWH(0, 0, lienzo.width, lienzo.height));
      if (caja.width < 8 || caja.height < 8) throw 'El dibujo es demasiado pequeño.';
      const escala = 2.0;
      final grabadora = ui.PictureRecorder();
      final c = Canvas(grabadora);
      c.scale(escala);
      c.translate(-caja.left, -caja.top);
      c.drawRect(caja, Paint()..color = Colors.white);
      _pintarTrazos(c, trazos);
      final img = await grabadora.endRecording().toImage((caja.width * escala).ceil(), (caja.height * escala).ceil());
      final datos = await img.toByteData(format: ui.ImageByteFormat.png);
      if (datos == null) throw 'No se pudo crear la imagen.';
      final dir = Directory('${Directory.systemTemp.path}/msn');
      await dir.create(recursive: true);
      final ruta = '${dir.path}/dibujo_${DateTime.now().millisecondsSinceEpoch}.png';
      await File(ruta).writeAsBytes(Uint8List.view(datos.buffer, datos.offsetInBytes, datos.lengthInBytes));
      if (mounted) Navigator.pop(context, ruta);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => guardando = false);
  }

  Widget muestraColor(Color c) {
    final activo = !goma && color == c;
    return GestureDetector(
      onTap: () => setState(() {
        color = c;
        goma = false;
      }),
      child: Container(
        width: 30,
        height: 30,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
            color: c, shape: BoxShape.circle, border: Border.all(color: activo ? azulOscuro : Colors.black26, width: activo ? 3 : 1)),
      ),
    );
  }

  Widget botonGoma() => GestureDetector(
        onTap: () => setState(() => goma = !goma),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
              color: goma ? azul : Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: azulOscuro, width: goma ? 3 : 1)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.backspace_outlined, size: 18, color: goma ? Colors.white : Colors.black87),
            const SizedBox(width: 5),
            Text('Borrador', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: goma ? Colors.white : Colors.black87)),
          ]),
        ),
      );

  // Evita perder el dibujo al volver atrás sin querer
  Future<void> confirmarSalida() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir y perder el dibujo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir dibujando')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salir')),
        ],
      ),
    );
    if (si == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: trazos.isEmpty,
        onPopInvokedWithResult: (salio, _) {
          if (!salio) confirmarSalida();
        },
        child: pantalla(),
      );

  Widget pantalla() => Scaffold(
        backgroundColor: const Color(0xFFD5E5F7),
        appBar: barra('Escritura a mano', [
          IconButton(tooltip: 'Deshacer', icon: const Icon(Icons.undo), onPressed: deshacer),
          IconButton(tooltip: 'Borrar todo', icon: const Icon(Icons.delete_outline), onPressed: borrarTodo),
        ]),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(4)),
                child: ClipRect(
                  child: LayoutBuilder(builder: (ctx, cons) {
                    lienzo = Size(cons.maxWidth, cons.maxHeight);
                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: abajo,
                      onPointerMove: mover,
                      onPointerUp: arriba,
                      onPointerCancel: arriba,
                      child: CustomPaint(painter: _Pintor(trazos), size: Size.infinite),
                    );
                  }),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                for (final c in colores) muestraColor(c),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(fit: BoxFit.scaleDown, child: botonGoma()),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                const Icon(Icons.edit, size: 18, color: Colors.black54),
                Expanded(child: Slider(min: 2, max: 16, value: grosor, onChanged: (v) => setState(() => grosor = v))),
                SizedBox(width: 26, child: Text(grosor.round().toString(), style: const TextStyle(color: Colors.black54))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: azul, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                  onPressed: guardando ? null : adjuntar,
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Adjuntar al chat', style: TextStyle(fontSize: 16)),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Dibujo dentro de la conversación: toca para agrandarlo y toca otra vez para reducirlo.
class DibujoChat extends StatefulWidget {
  final Map f;
  const DibujoChat(this.f, {super.key});
  @override
  State<DibujoChat> createState() => _DibujoChat();
}

class _DibujoChat extends State<DibujoChat> {
  bool grande = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, cons) {
        final maxAncho = cons.maxWidth.isFinite ? cons.maxWidth : 240.0;
        final ancho = grande ? maxAncho : math.min(150.0, maxAncho);
        return Align(
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            onTap: () => setState(() => grande = !grande),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topLeft,
              child: Container(
                width: ancho,
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Image.network(
                    'https://$host${widget.f['url']}',
                    headers: {'Authorization': 'Bearer $token'},
                    width: ancho,
                    fit: BoxFit.fitWidth,
                    cacheWidth: 900,
                    errorBuilder: (_, __, ___) => const SizedBox(width: 150, height: 90, child: Icon(Icons.broken_image, size: 48)),
                    loadingBuilder: (c, w, p) => p == null ? w : SizedBox(width: ancho, height: 90, child: const Center(child: CircularProgressIndicator())),
                  ),
                ),
              ),
            ),
          ),
        );
      });
}
