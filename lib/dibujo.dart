import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'hojas.dart';
import 'main.dart';

// Escritura a mano / dibujo con el dedo, con la ventana de Windows Live Messenger.

class _Trazo {
  final List<Offset> puntos;
  final List<double> anchos; // un grosor por punto (los trazos variables y caligráficos cambian de grosor)
  final Color color;
  final bool pincel;
  _Trazo(this.puntos, this.anchos, this.color, this.pincel);
}

void _pintarTrazos(Canvas c, List<_Trazo> trazos) {
  for (final t in trazos) {
    final pts = t.puntos;
    if (pts.isEmpty) continue;
    final suave = t.pincel ? const MaskFilter.blur(BlurStyle.normal, 0.9) : null;
    if (pts.length == 1) {
      c.drawCircle(pts.first, t.anchos.first / 2, Paint()..color = t.color..maskFilter = suave);
      continue;
    }
    final linea = Paint()
      ..color = t.color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true
      ..maskFilter = suave;
    for (var i = 1; i < pts.length; i++) {
      linea.strokeWidth = (t.anchos[i - 1] + t.anchos[i]) / 2;
      c.drawLine(pts[i - 1], pts[i], linea);
    }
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

/// Pantalla para dibujar o escribir con el dedo. Al enviar devuelve la ruta de un PNG.
class PantallaDibujo extends StatefulWidget {
  const PantallaDibujo({super.key});
  @override
  State<PantallaDibujo> createState() => _PantallaDibujo();
}

class _PantallaDibujo extends State<PantallaDibujo> {
  static const colores = [
    Color(0xFF0F2742),
    Color(0xFF0A72C7),
    Color(0xFFD9262A),
    Color(0xFF0E9A3E),
    Color(0xFFF2740F),
    Color(0xFF8E3CC8),
    Color(0xFFEE4E97),
    Color(0xFFF8C61B),
  ];
  static const _lineaAzul = Color(0xFF9BBBD0);
  static const _tinta = Color(0xFF1B3F6B);

  final trazos = <_Trazo>[];
  Color color = colores[1];
  double grosor = 2;
  bool variable = false, caligrafica = false, pincel = false, goma = false, guardando = false;
  Size lienzo = Size.zero;
  int? puntero;

  // ---------- Dibujo ----------
  double get _base => math.max(1.0, grosor * (pincel ? 2.2 : 1.0));

  double _ancho(Offset a, Offset b, double previo) {
    if (goma) return 18;
    var base = variable ? math.max(_base, 4.0) : _base;
    var f = 1.0;
    if (variable) f *= (1.7 - (b - a).distance / 10).clamp(0.5, 1.7).toDouble();
    if (caligrafica) {
      final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
      f *= 0.3 + 0.7 * math.sin(ang - math.pi / 4).abs();
      base = math.max(base, 3.0) * 1.6;
    }
    return previo * 0.7 + math.max(1.0, base * f) * 0.3;
  }

  void abajo(PointerDownEvent e) {
    if (puntero != null) return;
    puntero = e.pointer;
    final w = goma ? 18.0 : (variable ? math.max(_base, 4.0) : _base);
    setState(() => trazos.add(_Trazo([e.localPosition], [w], goma ? Colors.white : color, pincel && !goma)));
  }

  void mover(PointerMoveEvent e) {
    if (e.pointer != puntero || trazos.isEmpty) return;
    final t = trazos.last;
    final ult = t.puntos.last;
    if ((e.localPosition - ult).distance < 1.2) return;
    setState(() {
      t.anchos.add(_ancho(ult, e.localPosition, t.anchos.last));
      t.puntos.add(e.localPosition);
    });
  }

  void arriba(PointerEvent e) {
    if (e.pointer == puntero) puntero = null;
  }

  Future<void> limpiarTodo() async {
    if (trazos.isEmpty) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Limpiar todo el dibujo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Limpiar')),
        ],
      ),
    );
    if (si == true && mounted) setState(() => trazos.clear());
  }

  Future<void> enviar() async {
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
        for (final a in t.anchos) {
          maxGrosor = math.max(maxGrosor, a);
        }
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

  void cancelar() {
    if (trazos.isEmpty) {
      Navigator.pop(context);
    } else {
      confirmarSalida();
    }
  }

  // ---------- Piezas de la ventana ----------
  Widget cuadro() => Container(
        width: 76,
        height: 76,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF7C9DB1)),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFDFEFF), Color(0xFFD1E1EB)]),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEFF5F9), Color(0xFFC9DCE8)]),
          ),
          child: Stack(alignment: Alignment.center, children: [
            Positioned(left: 8, top: 6, child: Transform.rotate(angle: -0.5, child: const Icon(Icons.brush, size: 40, color: Color(0xFF4D79A6)))),
            Positioned(right: 4, bottom: 3, child: Image.asset('assets/imagenes/ic_wlm.png', width: 28, height: 28)),
          ]),
        ),
      );

  Widget pestana(IconData ic, bool sel, Color col, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Transform.translate(
          offset: Offset(0, sel ? 1 : 0),
          child: Container(
            width: 56,
            height: 36,
            margin: const EdgeInsets.only(left: 4),
            decoration: sel
                ? const BoxDecoration(
                    color: Color(0xFFF6FAFD),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                    border: Border(left: BorderSide(color: _lineaAzul), top: BorderSide(color: _lineaAzul), right: BorderSide(color: _lineaAzul)),
                  )
                : null,
            child: Icon(ic, size: 24, color: col),
          ),
        ),
      );

  Widget cabecera() => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF86CFF0), Color(0xFFBBE3F5), Color(0xFFEAF5FB)])),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Row(children: [
              cuadro(),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Escritura a mano (Ink / Dibujo)', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: azulTitulo)),
                  SizedBox(height: 3),
                  Text('Envía dibujos o notas manuscritas a la conversación', style: TextStyle(fontSize: 13.5, color: Color(0xFF2F3B46))),
                ]),
              ),
            ]),
          ),
          Container(
            height: 37,
            padding: const EdgeInsets.only(right: 14),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _lineaAzul))),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.end, children: [
              pestana(Icons.draw, !pincel, const Color(0xFF1F5FA8), () => setState(() {
                    pincel = false;
                    goma = false;
                  })),
              pestana(Icons.brush, pincel, const Color(0xFFB5683A), () => setState(() {
                    pincel = true;
                    goma = false;
                  })),
            ]),
          ),
        ]),
      );

  Widget muestra(Color c) {
    final activo = !goma && color == c;
    return GestureDetector(
      onTap: () => setState(() {
        color = c;
        goma = false;
      }),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: activo ? BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: c, width: 2.4)) : null,
        child: Container(
          width: activo ? 26 : 32,
          height: activo ? 26 : 32,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.black26, width: .8)),
        ),
      ),
    );
  }

  Widget paleta() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final c in colores) muestra(c)]),
      );

  Widget celda(Widget hijo, bool sel, VoidCallback f, {bool ultima = false}) => GestureDetector(
        onTap: f,
        child: Container(
          width: 38,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: ultima ? null : const Border(right: BorderSide(color: Color(0xFFB4C8D6))),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sel ? const [Color(0xFF6FB3E0), Color(0xFF2F7FBF)] : const [Color(0xFFFFFFFF), Color(0xFFE2ECF3)],
            ),
          ),
          child: hijo,
        ),
      );

  Widget grosores() {
    Widget px(double v) {
      final sel = !variable && grosor == v;
      return celda(Text('${v.round()}px', style: TextStyle(fontSize: 13, color: sel ? Colors.white : _tinta, fontWeight: sel ? FontWeight.w600 : FontWeight.normal)), sel, () => setState(() {
            grosor = v;
            variable = false;
          }));
    }

    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFF8FB0C6))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          px(2),
          px(4),
          px(8),
          celda(Icon(Icons.waves, size: 20, color: variable ? Colors.white : const Color(0xFF17507F)), variable, () => setState(() => variable = true), ultima: true),
        ]),
      ),
    );
  }

  Widget botonHerramienta(Widget hijo, bool activo, VoidCallback f, {double ancho = 0, String? ayuda}) {
    final b = GestureDetector(
      onTap: f,
      child: Container(
        height: 40,
        width: ancho > 0 ? ancho : null,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: activo ? const Color(0xFF3E7FB0) : const Color(0xFF9FB5C5)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: activo ? const [Color(0xFFCBE7F8), Color(0xFF8FC4E8)] : const [Color(0xFFFAFCFD), Color(0xFFDDE5EB)],
          ),
        ),
        child: hijo,
      ),
    );
    return ayuda == null ? b : Tooltip(message: ayuda, child: b);
  }

  Widget herramientas() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            grosores(),
            const SizedBox(width: 8),
            botonHerramienta(
              const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.backspace_outlined, size: 19, color: Color(0xFFD9788A)),
                SizedBox(width: 5),
                Text('Borrador', style: TextStyle(fontSize: 14, color: _tinta)),
              ]),
              goma,
              () => setState(() => goma = !goma),
            ),
            const SizedBox(width: 8),
            botonHerramienta(
              const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.delete_outline, size: 19, color: Color(0xFF5B7F99)),
                SizedBox(width: 5),
                Text('Limpiar todo', style: TextStyle(fontSize: 14, color: _tinta)),
              ]),
              false,
              limpiarTodo,
            ),
            const SizedBox(width: 8),
            botonHerramienta(
              Icon(Icons.history_edu, size: 21, color: caligrafica ? const Color(0xFF0E3F73) : const Color(0xFF1F4F82)),
              caligrafica,
              () => setState(() => caligrafica = !caligrafica),
              ancho: 44,
              ayuda: 'Pluma caligráfica',
            ),
          ]),
        ),
      );

  Widget zonaDibujo() => Container(
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFB4C8D6)),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 3)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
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
      );

  Widget botonPie(String texto, VoidCallback? f, {bool principal = false}) => Opacity(
        opacity: f == null ? .6 : 1,
        child: GestureDetector(
          onTap: f,
          child: Container(
            height: 42,
            padding: EdgeInsets.symmetric(horizontal: principal ? 14 : 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: principal ? const Color(0xFF1B5A94) : const Color(0xFF8C98A2), width: 1.2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: principal ? const [Color(0xFF66AEE0), Color(0xFF2F82C5), Color(0xFF1D6BB0), Color(0xFF2A78BA)] : const [Color(0xFFF8FAFB), Color(0xFFDFE5EA), Color(0xFFCDD5DB), Color(0xFFDFE5EA)],
                stops: const [0, .5, .52, 1],
              ),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (principal) ...[const Icon(Icons.send, size: 18, color: Colors.white), const SizedBox(width: 8)],
              Text(texto, style: TextStyle(fontSize: principal ? 15.5 : 16, fontWeight: principal ? FontWeight.w600 : FontWeight.normal, color: principal ? Colors.white : _tinta)),
            ]),
          ),
        ),
      );

  Widget pie() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            botonPie('Cancelar', cancelar),
            const SizedBox(width: 8),
            botonPie('Enviar dibujo al chat', guardando ? null : enviar, principal: true),
          ]),
          const SizedBox(height: 8),
          const Row(children: [
            LogoWindowsLive(tam: 22),
            SizedBox(width: 6),
            Text('Windows Live', style: TextStyle(fontSize: 16, color: Color(0xFF3F4B55))),
          ]),
        ]),
      );

  Widget ventana() => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF486F86), width: 1.3),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB4DCEC), Color(0xFFD6ECF6), Color(0xFFC3E1EF)]),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 3))],
        ),
        padding: const EdgeInsets.fromLTRB(7, 0, 7, 7),
        child: Column(children: [
          SizedBox(
            height: 30,
            child: Row(children: [
              const SizedBox(width: 3),
              Image.asset('assets/imagenes/ic_wlm.png', width: 20, height: 20),
            ]),
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFF2B6486), width: 1.2),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7FBFD), Color(0xFFE9F3F9)]),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Column(children: [cabecera(), paleta(), herramientas(), Expanded(child: zonaDibujo()), pie()]),
              ),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: trazos.isEmpty,
        onPopInvokedWithResult: (salio, _) {
          if (!salio) confirmarSalida();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF7DB8D3),
          resizeToAvoidBottomInset: false,
          body: SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: ventana())),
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
