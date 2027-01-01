import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'hojas.dart';
import 'main.dart';

// Escritura a mano: lápiz, pincel, resaltador, borrador, texto, figuras, mover y relleno.

enum _T { trazo, figura, texto, relleno }

class _Obj {
  _T tipo;
  List<Offset> p;
  Color color;
  double g; // grosor (o tamaño de letra)
  String texto, forma;
  Color? fondo;
  ui.Image? img;
  Size tam;
  bool resaltado, goma;
  List<double>? anchos;
  _Obj(this.tipo, this.p, this.color, this.g,
      {this.texto = '', this.forma = '', this.fondo, this.img, this.tam = Size.zero, this.resaltado = false, this.goma = false, this.anchos});

  _Obj copia() => _Obj(tipo, List.of(p), color, g,
      texto: texto, forma: forma, fondo: fondo, img: img, tam: tam, resaltado: resaltado, goma: goma, anchos: anchos == null ? null : List.of(anchos!));

  TextPainter get letra => TextPainter(
      text: TextSpan(text: texto, style: TextStyle(color: color, fontSize: g)), textDirection: TextDirection.ltr)
    ..layout();

  Rect get caja {
    if (tipo == _T.texto) return p.first & letra.size;
    if (tipo == _T.relleno) return p.first & tam;
    var r = Rect.fromPoints(p.first, p.first);
    for (final q in p) {
      r = r.expandToInclude(Rect.fromPoints(q, q));
    }
    return r.inflate(g / 2);
  }

  Path get figura {
    final r = Rect.fromPoints(p[0], p[1]);
    Path poli(List<Offset> l) => Path()..addPolygon(l, true);
    switch (forma) {
      case 'circulo':
        return Path()..addOval(r);
      case 'triangulo':
        return poli([r.topCenter, r.bottomRight, r.bottomLeft]);
      case 'estrella':
        return poli([
          for (var i = 0; i < 10; i++)
            r.center + Offset(math.sin(i * math.pi / 5) * r.width / 2, -math.cos(i * math.pi / 5) * r.height / 2) * (i.isEven ? 1.0 : .45)
        ]);
      case 'linea':
      case 'flecha':
        final c = Path()
          ..moveTo(p[0].dx, p[0].dy)
          ..lineTo(p[1].dx, p[1].dy);
        if (forma == 'flecha') {
          final a = (p[1] - p[0]).direction;
          for (final d in const [2.6, -2.6]) {
            final q = p[1] + Offset.fromDirection(a + d, 10 + g * 2);
            c
              ..moveTo(p[1].dx, p[1].dy)
              ..lineTo(q.dx, q.dy);
          }
        }
        return c;
      default:
        return Path()..addRect(r);
    }
  }

  void pintar(Canvas c) {
    final borde = Paint()
      ..color = resaltado ? color.withAlpha(90) : color
      ..style = PaintingStyle.stroke
      ..strokeWidth = g
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (tipo) {
      case _T.relleno:
        final i = img!;
        c.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), p.first & tam, Paint());
      case _T.texto:
        letra.paint(c, p.first);
      case _T.figura:
        final f = figura;
        if (fondo != null && forma != 'linea' && forma != 'flecha') c.drawPath(f, Paint()..color = fondo!);
        c.drawPath(f, borde);
      case _T.trazo:
        if (p.length == 1) {
          c.drawCircle(p.first, g / 2, Paint()..color = borde.color);
        } else if (anchos != null) {
          for (var i = 1; i < p.length; i++) {
            c.drawLine(p[i - 1], p[i], borde..strokeWidth = anchos![i]);
          }
        } else {
          final camino = Path()..moveTo(p.first.dx, p.first.dy);
          for (final q in p.skip(1)) {
            camino.lineTo(q.dx, q.dy);
          }
          c.drawPath(camino, borde);
        }
    }
  }
}

class _Pintor extends CustomPainter {
  final List<_Obj> l;
  final _Obj? sel;
  _Pintor(this.l, this.sel, Listenable tic) : super(repaint: tic);

  @override
  void paint(Canvas c, Size s) {
    for (final o in l) {
      o.pintar(c);
    }
    if (sel != null) {
      final r = sel!.caja.inflate(4);
      c.drawRect(r, Paint()..color = const Color(0xFF0A63E8)..style = PaintingStyle.stroke);
      c.drawCircle(r.bottomRight, 10, Paint()..color = const Color(0xFF0A63E8)); // tirador de tamaño
    }
  }

  @override
  bool shouldRepaint(covariant _Pintor old) => true;
}

/// Pantalla para dibujar o escribir con el dedo. Al enviar devuelve la ruta de un PNG.
class PantallaDibujo extends StatefulWidget {
  const PantallaDibujo({super.key});
  @override
  State<PantallaDibujo> createState() => _PantallaDibujo();
}

class _PantallaDibujo extends State<PantallaDibujo> {
  static const colores = [
    Color(0xFF1A1A1A), Color(0xFFFFFFFF), Color(0xFF0A63E8), Color(0xFFEF1C22), Color(0xFF0FAA1C),
    Color(0xFFFB8A10), Color(0xFF8E0BF5), Color(0xFFFC3E98), Color(0xFFFFDD10),
  ];
  static const azulSel = Color(0xFF0A7BE8);

  var objs = <_Obj>[];
  final antes = <List<_Obj>>[], despues = <List<_Obj>>[];
  final tic = ValueNotifier<int>(0);
  int herramienta = 0; // 0 lápiz, 1 pincel, 2 resaltador, 3 borrador, 4 texto, 5 figuras, 6 mover
  Color color = colores[2];
  double grosor = 4;
  bool relleno = false, caligrafica = false, guardando = false, ocupado = false, estirando = false, movido = false;
  String forma = 'cuadrado';
  _Obj? sel, actual;
  var grupo = <_Obj>[];
  Size lienzo = Size.zero;
  Offset inicio = Offset.zero, ultimo = Offset.zero;
  int? puntero;

  @override
  void dispose() {
    tic.dispose();
    super.dispose();
  }

  List<_Obj> _foto() => [for (final o in objs) o.copia()];

  void _paso() {
    antes.add(_foto());
    if (antes.length > 40) antes.removeAt(0);
    despues.clear();
  }

  void _volver(List<List<_Obj>> de, List<List<_Obj>> a) {
    if (puntero != null || ocupado || de.isEmpty) return;
    setState(() {
      a.add(_foto());
      objs = de.removeLast();
      sel = null;
    });
  }

  void abajo(PointerDownEvent e) {
    if (puntero != null || ocupado) return;
    puntero = e.pointer;
    final q = e.localPosition;
    inicio = ultimo = q;
    movido = false;
    actual = null;
    if (herramienta == 6) {
      estirando = sel != null && (sel!.caja.inflate(4).bottomRight - q).distance < 24;
      if (!estirando) {
        final hay = objs.reversed.where((o) => !o.goma && o.caja.inflate(10).contains(q));
        // Si hay varios, gana el más pequeño: así se puede coger algo dentro de otra figura
        sel = null;
        for (final o in hay) {
          if (sel == null || o.caja.width * o.caja.height < sel!.caja.width * sel!.caja.height) sel = o;
        }
      }
      if (sel != null) {
        _paso();
        final r = sel!.caja;
        // Los rellenos que están dentro se mueven con su figura
        grupo = [sel!, ...objs.where((o) => o != sel && o.tipo == _T.relleno && sel!.tipo != _T.relleno && r.contains(o.caja.center))];
        objs.removeWhere(grupo.contains);
        objs.addAll(grupo);
      }
      setState(() {});
    } else if (herramienta == 5) {
      actual = _Obj(_T.figura, [q, q], color, grosor, forma: forma, fondo: relleno ? color : null);
    } else if (herramienta < 4) {
      actual = _Obj(_T.trazo, [q], herramienta == 3 ? Colors.white : color,
          herramienta == 3 ? 10 + grosor * 2 : (herramienta == 2 ? grosor * 4 : (herramienta == 1 ? grosor * 2 : grosor)),
          resaltado: herramienta == 2, goma: herramienta == 3);
      if (herramienta == 1 || (herramienta == 0 && caligrafica)) actual!.anchos = [actual!.g];
    }
  }

  void mover(PointerMoveEvent e) {
    if (e.pointer != puntero) return;
    final q = e.localPosition;
    if ((q - inicio).distance > 6) movido = true;
    if (herramienta == 6 && sel != null) {
      if (estirando) {
        final r = sel!.caja;
        final ancla = r.topLeft;
        final antesD = math.max(20.0, (ultimo - ancla).distance);
        final k = ((q - ancla).distance / antesD).clamp(.8, 1.25);
        for (final o in grupo) {
          o.p = [for (final x in o.p) ancla + (x - ancla) * k];
          o.tam = o.tam * k;
          if (o.tipo == _T.texto) o.g *= k;
        }
      } else {
        for (final o in grupo) {
          o.p = [for (final x in o.p) x + (q - ultimo)];
        }
      }
      ultimo = q;
      tic.value++;
      return;
    }
    final a = actual;
    if (a == null || !movido) return;
    if (!objs.contains(a)) {
      _paso();
      setState(() => objs.add(a));
    }
    if (a.tipo == _T.figura) {
      a.p[1] = q;
    } else {
      if (a.anchos != null) {
        final d = q - a.p.last;
        final f = herramienta == 1 ? (1.6 - d.distance / 14).clamp(.4, 1.5) : .35 + math.sin(d.direction - math.pi / 4).abs() * 1.3;
        a.anchos!.add(a.anchos!.last * .7 + a.g * f * .3);
      }
      a.p.add(q);
    }
    tic.value++;
  }

  Future<void> arriba(PointerEvent e) async {
    if (e.pointer != puntero) return;
    puntero = null;
    if (e is PointerCancelEvent || movido) {
      setState(() {});
      return;
    }
    // Un toque sin arrastrar
    if (relleno && herramienta != 3 && herramienta != 4 && herramienta != 6) {
      await rellenar(inicio);
    } else if (herramienta == 4) {
      await escribir(inicio);
    } else if (actual != null && actual!.tipo == _T.trazo) {
      _paso();
      setState(() => objs.add(actual!));
    } else if (herramienta == 5) {
      _paso();
      setState(() => objs.add(actual!..p = [inicio - const Offset(45, 45), inicio + const Offset(45, 45)]));
    }
  }

  Future<ui.Image> _imagen(Rect r, double escala) {
    final g = ui.PictureRecorder();
    final c = Canvas(g)
      ..scale(escala)
      ..translate(-r.left, -r.top);
    c.drawRect(r, Paint()..color = Colors.white);
    for (final o in objs) {
      o.pintar(c);
    }
    return g.endRecording().toImage((r.width * escala).ceil(), (r.height * escala).ceil());
  }

  // Rellena toda la zona cerrada donde se toca
  Future<void> rellenar(Offset q) async {
    // Dentro de una figura geométrica: se rellena la propia figura (y así se mueve con ella)
    for (final o in objs.reversed) {
      if (o.tipo == _T.figura && o.forma != 'linea' && o.forma != 'flecha' && o.figura.contains(q)) {
        _paso();
        setState(() => objs.firstWhere((x) => x == o).fondo = color);
        return;
      }
    }
    ocupado = true;
    try {
      const k = 1.5;
      final img = await _imagen(Offset.zero & lienzo, k);
      final w = img.width, h = img.height;
      final d = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      img.dispose();
      final s = (q.dy * k).toInt().clamp(0, h - 1) * w + (q.dx * k).toInt().clamp(0, w - 1);
      bool igual(int i) => (d[i * 4] - d[s * 4]).abs() + (d[i * 4 + 1] - d[s * 4 + 1]).abs() + (d[i * 4 + 2] - d[s * 4 + 2]).abs() < 90;
      final visto = Uint8List(w * h)..[s] = 1;
      final pila = <int>[s];
      var x0 = w, y0 = h, x1 = 0, y1 = 0;
      while (pila.isNotEmpty) {
        final i = pila.removeLast();
        final x = i % w, y = i ~/ w;
        if (x == 0 || y == 0 || x == w - 1 || y == h - 1) {
          if (mounted) aviso(context, 'Esa zona no está cerrada.');
          return;
        }
        x0 = math.min(x0, x);
        y0 = math.min(y0, y);
        x1 = math.max(x1, x);
        y1 = math.max(y1, y);
        for (final n in [i - 1, i + 1, i - w, i + w]) {
          if (visto[n] == 0 && igual(n)) {
            visto[n] = 1;
            pila.add(n);
          }
        }
      }
      x0--;
      y0--;
      x1++;
      y1++;
      final aw = x1 - x0 + 1, ah = y1 - y0 + 1;
      final m = Uint8List(aw * ah * 4);
      final v = color.value;
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          final i = y * w + x;
          // Un píxel de margen para que no quede borde blanco
          if (visto[i] == 1 || (x > 0 && visto[i - 1] == 1) || (x < w - 1 && visto[i + 1] == 1) || (y > 0 && visto[i - w] == 1) || (y < h - 1 && visto[i + w] == 1)) {
            m.setAll(((y - y0) * aw + x - x0) * 4, [(v >> 16) & 255, (v >> 8) & 255, v & 255, 255]);
          }
        }
      }
      final fin = Completer<ui.Image>();
      ui.decodeImageFromPixels(m, aw, ah, ui.PixelFormat.rgba8888, fin.complete);
      final mancha = await fin.future;
      if (!mounted) return;
      _paso();
      setState(() => objs.add(_Obj(_T.relleno, [Offset(x0 / k, y0 / k)], color, 0, img: mancha, tam: Size(aw / k, ah / k))));
    } finally {
      ocupado = false;
    }
  }

  Future<void> escribir(Offset q) async {
    final campo = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Escribir texto'),
        content: TextField(controller: campo, autofocus: true, maxLines: 3, minLines: 1),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, campo.text.trim()), child: const Text('Poner')),
        ],
      ),
    );
    if (t == null || t.isEmpty || !mounted) return;
    _paso();
    setState(() => objs.add(_Obj(_T.texto, [q], color, 14 + grosor * 3, texto: t)));
  }

  void ponerColor(Color c) {
    setState(() {
      color = c;
      if (herramienta == 3) herramienta = 0;
      if (herramienta == 6 && sel != null) {
        _paso();
        sel!.color = c;
        if (sel!.fondo != null) sel!.fondo = c;
      }
    });
  }

  Future<void> paletaColores() async {
    var h = HSVColor.fromColor(color);
    final c = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, poner) {
        Widget barra(String n, double v, double max, ValueChanged<double> f) =>
            Row(children: [SizedBox(width: 62, child: Text(n)), Expanded(child: Slider(value: v, max: max, onChanged: f))]);
        return AlertDialog(
          title: const Text('Elegir color'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(height: 48, color: h.toColor()),
            Container(height: 12, margin: const EdgeInsets.only(top: 12), decoration: BoxDecoration(gradient: LinearGradient(colors: [for (var i = 0; i <= 6; i++) HSVColor.fromAHSV(1, i * 60.0, 1, 1).toColor()]))),
            barra('Tono', h.hue, 360, (v) => poner(() => h = h.withHue(v))),
            barra('Intensidad', h.saturation, 1, (v) => poner(() => h = h.withSaturation(v))),
            barra('Brillo', h.value, 1, (v) => poner(() => h = h.withValue(v))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, h.toColor()), child: const Text('Usar')),
          ],
        );
      }),
    );
    if (c != null && mounted) ponerColor(c);
  }

  Future<void> elegirForma() async {
    setState(() {
      herramienta = 5;
      sel = null;
    });
    const formas = {'cuadrado': '▭ Cuadrado / rectángulo', 'circulo': '◯ Círculo / óvalo', 'triangulo': '△ Triángulo', 'estrella': '☆ Estrella', 'linea': '╱ Línea', 'flecha': '→ Flecha'};
    final f = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          for (final e in formas.entries) ListTile(title: Text(e.value), selected: forma == e.key, onTap: () => Navigator.pop(c, e.key)),
        ]),
      ),
    );
    if (f != null && mounted) setState(() => forma = f);
  }

  Future<bool> _preguntar(String t, String si) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text(t), actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
        ]),
      ) ==
      true;

  Future<void> borrarBoton() async {
    if (sel != null) {
      _paso();
      setState(() {
        objs.remove(sel);
        sel = null;
      });
    } else if (objs.isNotEmpty && await _preguntar('¿Limpiar todo el dibujo?', 'Limpiar') && mounted) {
      _paso();
      setState(() => objs = []);
    }
  }

  Future<void> salir() async {
    if (objs.isEmpty || await _preguntar('¿Salir y perder el dibujo?', 'Salir')) {
      if (mounted) Navigator.pop(context);
    }
  }

  void ayuda() => showDialog(
        context: context,
        builder: (c) => const AlertDialog(
          title: Text('Ayuda'),
          content: Text('• Figuras: elige una y arrastra para darle tamaño.\n'
              '• Mover: toca algo y arrástralo. El punto azul cambia su tamaño. Toca un color para cambiárselo.\n'
              '• Relleno «Sí»: toca un color y toca dentro de una zona cerrada.\n'
              '• Texto: toca donde quieras escribir.\n'
              '• Mantén pulsado Lápiz para la pluma caligráfica.\n'
              '• La papelera borra lo elegido o limpia todo.'),
        ),
      );

  Future<void> enviar() async {
    if (objs.every((o) => o.goma)) {
      aviso(context, 'Dibuja o escribe algo primero.');
      return;
    }
    setState(() => guardando = true);
    try {
      var caja = objs.where((o) => !o.goma).map((o) => o.caja).reduce((a, b) => a.expandToInclude(b));
      caja = caja.inflate(14).intersect(Offset.zero & lienzo);
      if (caja.width < 8 || caja.height < 8) throw 'El dibujo es demasiado pequeño.';
      final img = await _imagen(caja, 2);
      final datos = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('${Directory.systemTemp.path}/msn');
      await dir.create(recursive: true);
      final ruta = '${dir.path}/dibujo_${DateTime.now().millisecondsSinceEpoch}.png';
      await File(ruta).writeAsBytes(datos!.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes));
      if (mounted) Navigator.pop(context, ruta);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => guardando = false);
  }

  // ---------- Ventana sobre la imagen de fondo (969 px de ancho) ----------
  Widget ventana(BoxConstraints cons) {
    final k = cons.maxWidth / 969, alto = cons.maxHeight;
    Widget en(double x, double y, double w, double h, Widget hijo) => Positioned(left: x * k, top: y * k, width: w * k, height: h * k, child: hijo);
    Widget toque(VoidCallback f, {VoidCallback? largo, bool marcado = false}) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: f,
          onLongPress: largo,
          child: Container(
              decoration: marcado
                  ? BoxDecoration(color: const Color(0x330A7BE8), border: Border.all(color: azulSel, width: 1.5), borderRadius: BorderRadius.circular(12 * k))
                  : null),
        );
    Widget opcion(String t, bool v) => GestureDetector(
          onTap: () => setState(() => relleno = v),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: relleno == v ? azulSel : Colors.white, borderRadius: BorderRadius.circular(14 * k), border: Border.all(color: azulSel)),
            child: Text(t, style: TextStyle(fontSize: 26 * k, fontWeight: FontWeight.bold, color: relleno == v ? Colors.white : const Color(0xFF0B2A55))),
          ),
        );
    Widget fondo(String n) => Image.asset('assets/imagenes/$n.png', fit: BoxFit.fill);
    const celdas = <double>[244, 354, 453, 554, 653, 739, 835, 939];
    return Stack(children: [
      Positioned(left: 0, right: 0, top: 684 * k, bottom: 175 * k, child: fondo('mano_medio')),
      en(0, 0, 969, 686, fondo('mano_arriba')),
      Positioned(left: 0, right: 0, bottom: 0, height: 177 * k, child: fondo('mano_abajo')),
      en(865, 85, 75, 75, toque(ayuda)),
      en(32, 350, 95, 78, toque(() => _volver(antes, despues))),
      en(138, 350, 95, 78, toque(() => _volver(despues, antes))),
      for (var i = 0; i < 7; i++)
        en(celdas[i], 336, celdas[i + 1] - celdas[i], 110, toque(
            i == 5
                ? elegirForma
                : () => setState(() {
                      herramienta = i;
                      if (i == 0) caligrafica = false;
                      if (i != 6) sel = null;
                    }),
            largo: i == 0
                ? () {
                    setState(() {
                      herramienta = 0;
                      caligrafica = true;
                    });
                    aviso(context, 'Pluma caligráfica');
                  }
                : null,
            marcado: herramienta == i)),
      en(150, 478, 310, 60, Slider(value: grosor, min: 1, max: 12, activeColor: azulSel, onChanged: (v) => setState(() => grosor = v.roundToDouble()))),
      en(462, 478, 80, 60, Center(child: Text('${grosor.round()} px', style: TextStyle(fontSize: 26 * k, color: const Color(0xFF0B2A55))))),
      en(684, 481, 120, 56, opcion('Sí', true)),
      en(818, 481, 112, 56, opcion('No', false)),
      for (final (i, x) in const [200.0, 274, 349, 425, 499, 573, 647, 722, 797].indexed)
        en(x - 37, 578, 74, 74, GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ponerColor(colores[i]),
          child: Container(decoration: color == colores[i] ? BoxDecoration(shape: BoxShape.circle, border: Border.all(color: azulSel, width: 2.5)) : null),
        )),
      en(848, 578, 88, 76, toque(paletaColores, marcado: !colores.contains(color))),
      Positioned(
        left: 28 * k,
        width: 916 * k,
        top: 686 * k,
        height: alto - (686 + 177) * k,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18 * k),
          child: Container(
            color: Colors.white,
            child: LayoutBuilder(builder: (_, c) {
              lienzo = c.biggest;
              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: abajo,
                onPointerMove: mover,
                onPointerUp: arriba,
                onPointerCancel: arriba,
                child: RepaintBoundary(child: CustomPaint(painter: _Pintor(objs, sel, tic), size: Size.infinite)),
              );
            }),
          ),
        ),
      ),
      Positioned(right: 40 * k, bottom: 190 * k, child: IconButton(icon: const Icon(Icons.delete_outline, color: Color(0xFF0B2A55)), onPressed: borrarBoton)),
      Positioned(left: 26 * k, width: 422 * k, bottom: 69 * k, height: 88 * k, child: toque(salir)),
      Positioned(left: 466 * k, width: 478 * k, bottom: 66 * k, height: 91 * k, child: toque(() {
        if (!guardando) enviar();
      })),
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: objs.isEmpty,
        onPopInvokedWithResult: (salio, _) {
          if (!salio) salir();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF0A6CE0),
          resizeToAvoidBottomInset: false,
          body: SafeArea(child: LayoutBuilder(builder: (_, c) => ventana(c))),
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
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, cons) {
        final maxAncho = cons.maxWidth.isFinite ? cons.maxWidth : 240.0;
        final ancho = math.min(180.0, maxAncho);
        return Align(
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => Visor(widget.f))),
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
