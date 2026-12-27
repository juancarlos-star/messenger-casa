// Pizarra en directo: los dos dibujan sobre la videollamada
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'llamada.dart' show senal;

const _colores = [0xFFFFEB3B, 0xFFFF1744, 0xFF00E676, 0xFF29B6F6, 0xFFFFFFFF, 0xFF000000];

class _Trazo {
  final int color;
  final List<Offset> puntos = []; // de 0 a 1, para que coincida en pantallas distintas
  _Trazo(this.color);
}

class DatosPizarra extends ChangeNotifier {
  final String para;
  DatosPizarra(this.para);

  final Map<String, _Trazo> _trazos = {};
  final List<double> _pendientes = [];
  Timer? _envio;
  int _numero = 0;
  int color = _colores.first;

  void elegirColor(int c) {
    color = c;
    notifyListeners();
  }

  void empezar(Offset p) {
    _mandar();
    _numero++;
    _trazos['yo$_numero'] = _Trazo(color);
    seguir(p);
  }

  void seguir(Offset p) {
    final t = _trazos['yo$_numero'];
    if (t == null) return;
    t.puntos.add(p);
    _pendientes.addAll([p.dx, p.dy]);
    // Los puntos se envían en grupos para no saturar el servidor
    _envio ??= Timer(const Duration(milliseconds: 80), _mandar);
    notifyListeners();
  }

  void _mandar() {
    _envio?.cancel();
    _envio = null;
    final t = _trazos['yo$_numero'];
    if (_pendientes.isEmpty || t == null) return;
    senal(para, {'k': 'pizarra', 'a': 't', 'id': _numero, 'c': t.color, 'p': List<double>.of(_pendientes)});
    _pendientes.clear();
  }

  void borrar() {
    _limpiar();
    senal(para, {'k': 'pizarra', 'a': 'borrar'});
  }

  void _limpiar() {
    _envio?.cancel();
    _envio = null;
    _pendientes.clear();
    _trazos.clear();
    notifyListeners();
  }

  // Lo que llega del otro móvil. Devuelve true si es un dibujo nuevo
  bool recibir(Map d) {
    if (d['a'] == 'borrar') {
      _limpiar();
      return false;
    }
    final t = _trazos.putIfAbsent('otro${d['id']}', () => _Trazo((d['c'] as num).toInt()));
    final p = d['p'] as List;
    for (var i = 0; i + 1 < p.length; i += 2) {
      t.puntos.add(Offset((p[i] as num).toDouble(), (p[i + 1] as num).toDouble()));
    }
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _envio?.cancel();
    super.dispose();
  }
}

class Pizarra extends StatelessWidget {
  final DatosPizarra datos;
  const Pizarra(this.datos, {super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: LayoutBuilder(builder: (context, c) {
            Offset punto(Offset o) => Offset((o.dx / c.maxWidth).clamp(0.0, 1.0), (o.dy / c.maxHeight).clamp(0.0, 1.0));
            return Stack(children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onPanStart: (e) => datos.empezar(punto(e.localPosition)),
                  onPanUpdate: (e) => datos.seguir(punto(e.localPosition)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: const Color(0x22FFFFFF), border: Border.all(color: Colors.white54)),
                    child: CustomPaint(painter: _Pintor(datos), size: Size.infinite),
                  ),
                ),
              ),
              Positioned(
                left: 4,
                right: 4,
                bottom: 4,
                child: AnimatedBuilder(
                  animation: datos,
                  builder: (context, _) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    for (final color in _colores)
                      GestureDetector(
                        onTap: () => datos.elegirColor(color),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Color(color),
                            shape: BoxShape.circle,
                            border: Border.all(color: datos.color == color ? Colors.white : Colors.white38, width: datos.color == color ? 4 : 1),
                          ),
                        ),
                      ),
                    IconButton(onPressed: datos.borrar, icon: const Icon(Icons.delete, color: Colors.white), tooltip: 'Borrar todo'),
                  ]),
                ),
              ),
            ]);
          }),
        ),
      );
}

class _Pintor extends CustomPainter {
  final DatosPizarra datos;
  _Pintor(this.datos) : super(repaint: datos);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    for (final t in datos._trazos.values) {
      if (t.puntos.isEmpty) continue;
      final lapiz = Paint()
        ..color = Color(t.color)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      Offset real(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
      final inicio = real(t.puntos.first);
      final camino = Path()..moveTo(inicio.dx, inicio.dy);
      for (final p in t.puntos) {
        final r = real(p);
        camino.lineTo(r.dx, r.dy);
      }
      canvas.drawPath(camino, lapiz);
    }
  }

  @override
  bool shouldRepaint(_Pintor old) => true;
}

// Explicación que se abre desde "Más funciones"
class AyudaPizarra extends StatelessWidget {
  const AyudaPizarra({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pizarra en directo')),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Haz una videollamada y, cuando ponga "Conectado", pulsa el botón del lápiz. '
            'Los dos podéis dibujar a la vez. La papelera borra el dibujo en los dos móviles.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      );
}
