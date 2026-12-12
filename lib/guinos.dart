import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

// ---------- Guiños: animaciones con sonido, como en Windows Live Messenger ----------

class Guino {
  final String id, nombre;
  final int ms; // lo que dura entre animación y sonido
  final double ancho, alto; // tamaño original de la animación, en píxeles
  const Guino(this.id, this.nombre, this.ms, this.ancho, this.alto);

  String get cuadros => 'assets/guinos/guino_$id.frm'; // fotogramas de la animación
  String get miniatura => 'assets/guinos/mini_$id.png';
  String get sonido => 'guinos/guino_$id.mp3'; // AssetSource ya parte de la carpeta assets/
  // El guiño viaja como un mensaje normal con este texto exacto
  String get texto => '💫 Guiño: $nombre';
}

const guinos = <Guino>[
  Guino('bouncy_ball', 'Pelota rebotando', 7221, 472, 424),
  Guino('bow', 'Reverencia', 10209, 480, 292),
  Guino('crying', 'Llorando', 7968, 304, 278),
  Guino('dancer', 'Bailarín', 16268, 197, 446),
  Guino('dancing_pig', 'Cerdito bailarín', 11205, 276, 439),
  Guino('frog', 'Rana', 9711, 480, 275),
  Guino('guitar_smash', 'Guitarrazo', 6723, 428, 362),
  Guino('heart', 'Corazón', 6138, 375, 354),
  Guino('kiss', 'Beso', 6723, 400, 300),
  Guino('knock', 'Toc toc', 2436, 480, 383),
  Guino('laughing_girl', 'Risas', 9047, 390, 233),
  Guino('lightbulb', 'Idea', 7055, 422, 436),
  Guino('silly_face', 'Cara tonta', 7000, 224, 385),
  Guino('ufo', 'Ovni', 9240, 480, 357),
  Guino('water_balloon', 'Globo de agua', 7221, 480, 404),
];

Guino? guinoDeTexto(String t) {
  final s = t.trim();
  for (final g in guinos) {
    if (g.texto == s) return g;
  }
  return null;
}

// Para que un guiño recibido no suene como un mensaje normal
bool eventoEsGuino(Map e) {
  final m = e['message'];
  return m is Map && m['file'] == null && guinoDeTexto('${m['text'] ?? ''}') != null;
}

// ---------- Sonido ----------
AudioPlayer? _sonidoGuino;

Future<void> detenerSonidoGuino() async {
  final p = _sonidoGuino;
  _sonidoGuino = null;
  if (p == null) return;
  try {
    await p.stop();
  } catch (_) {}
  p.dispose().catchError((_) {});
}

// Posición real del audio (en ms). La animación se engancha a ella para ir a la vez que el sonido.
final _posGuino = StreamController<int>.broadcast();
Stream<int> get posicionGuino => _posGuino.stream;

Future<void> sonarGuino(Guino g) async {
  await detenerSonidoGuino();
  final p = AudioPlayer();
  _sonidoGuino = p;
  p.onPlayerComplete.listen((_) {
    if (identical(_sonidoGuino, p)) _sonidoGuino = null;
    p.dispose().catchError((_) {});
  });
  p.onPositionChanged.listen((d) {
    if (identical(_sonidoGuino, p)) _posGuino.add(d.inMilliseconds);
  });
  try {
    // Primero se prepara el sonido (esto es lo que tardaba) y solo entonces arranca
    await p.setSource(AssetSource(g.sonido));
    if (!identical(_sonidoGuino, p)) return;
    await p.resume();
    if (identical(_sonidoGuino, p)) _posGuino.add(0);
  } catch (_) {}
}

// ---------- Ventana para elegir el guiño ----------
class SelectorGuinos extends StatelessWidget {
  const SelectorGuinos({super.key});

  @override
  Widget build(BuildContext context) {
    const azulTexto = Color(0xFF1B4A8A);
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: const BorderSide(color: Color(0xFF9FC3E4))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFBFDDF6), Color(0xFFE6F2FC)])),
          child: const Text('Elige un guiño', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: azulTexto)),
        ),
        Flexible(
          child: GridView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.82),
            itemCount: guinos.length,
            itemBuilder: (_, i) {
              final g = guinos[i];
              return InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => Navigator.pop(context, g),
                child: Container(
                  decoration: BoxDecoration(
                      color: const Color(0xFFF1F7FD), border: Border.all(color: const Color(0xFFD0E2F4)), borderRadius: BorderRadius.circular(6)),
                  padding: const EdgeInsets.all(4),
                  child: Column(children: [
                    Expanded(child: Image.asset(g.miniatura, fit: BoxFit.contain)),
                    const SizedBox(height: 2),
                    Text(g.nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: azulTexto)),
                  ]),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ),
      ]),
    );
  }
}

// ---------- La animación sobre la ventana del chat ----------
// Los fotogramas están en un archivo .frm: [n] y, por cada uno, [inicio en ms][tamaño][imagen WebP].
// Los dibuja la propia app siguiendo un reloj, así no depende de que Android anime imágenes.
class GuinoVista extends StatefulWidget {
  final Guino g;
  final VoidCallback alListo; // se avisa cuando se ve el primer fotograma (ahí empieza el sonido)
  final VoidCallback alTocar;
  const GuinoVista(this.g, this.alListo, this.alTocar, {super.key});

  @override
  State<GuinoVista> createState() => _GuinoVistaState();
}

class _GuinoVistaState extends State<GuinoVista> with SingleTickerProviderStateMixin {
  late final Ticker _reloj;
  final _datos = <Uint8List>[];
  final _inicio = <int>[];
  final _listas = <int, ui.Image>{};
  final _pedidas = <int>{};
  int _mostrado = -1;
  bool _vivo = true, _listo = false;
  int _ajuste = 0, _ultimoMs = 0;
  int? _pendiente;
  StreamSubscription<int>? _subAudio;

  @override
  void initState() {
    super.initState();
    _reloj = createTicker(_paso);
    _subAudio = posicionGuino.listen(_audio);
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final bd = await rootBundle.load(widget.g.cuadros);
      final n = bd.getUint32(0, Endian.little);
      var p = 4;
      for (var i = 0; i < n; i++) {
        final ini = bd.getUint32(p, Endian.little);
        final len = bd.getUint32(p + 4, Endian.little);
        p += 8;
        _inicio.add(ini);
        _datos.add(bd.buffer.asUint8List(bd.offsetInBytes + p, len));
        p += len;
      }
      if (_datos.isEmpty) return;
      await _decodificar(0);
      if (!_vivo || !_listas.containsKey(0)) return;
      setState(() => _mostrado = 0);
      _listo = true;
      widget.alListo(); // aquí empieza a prepararse el sonido; la animación espera a que suene
      final pend = _pendiente;
      if (pend != null) _audio(pend);
    } catch (_) {}
  }

  Future<void> _decodificar(int i) async {
    if (_listas.containsKey(i) || !_pedidas.add(i)) return;
    try {
      final codec = await ui.instantiateImageCodec(_datos[i]);
      final cuadro = await codec.getNextFrame();
      codec.dispose();
      if (_vivo) {
        _listas[i] = cuadro.image;
      } else {
        cuadro.image.dispose();
      }
    } catch (_) {}
    _pedidas.remove(i);
  }

  // El audio manda: la animación arranca cuando suena y se corrige si se desfasa
  void _audio(int pos) {
    if (!_vivo) return;
    if (!_listo) {
      _pendiente = pos;
      return;
    }
    if (!_reloj.isActive) {
      _ajuste = pos;
      _reloj.start();
      return;
    }
    final dif = pos - (_ultimoMs + _ajuste);
    if (dif.abs() > 120) _ajuste += dif;
  }

  void _paso(Duration t) {
    _ultimoMs = t.inMilliseconds;
    final ms = _ultimoMs + _ajuste;
    var objetivo = 0;
    for (var i = 0; i < _inicio.length; i++) {
      if (_inicio[i] <= ms) {
        objetivo = i;
      } else {
        break;
      }
    }
    for (var i = objetivo; i < objetivo + 6 && i < _datos.length; i++) {
      _decodificar(i);
    }
    var i = objetivo;
    while (i > _mostrado && !_listas.containsKey(i)) {
      i--;
    }
    if (i > _mostrado) {
      setState(() => _mostrado = i);
      final viejos = <ui.Image>[];
      for (final k in _listas.keys.where((k) => k < i - 1).toList()) {
        final im = _listas.remove(k);
        if (im != null) viejos.add(im);
      }
      _soltar(viejos);
    }
  }

  // Se sueltan después de pintar, para no borrar una imagen que aún se está dibujando
  void _soltar(List<ui.Image> imagenes) {
    if (imagenes.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final im in imagenes) {
        im.dispose();
      }
    });
  }

  @override
  void dispose() {
    _vivo = false;
    _subAudio?.cancel();
    _reloj.dispose();
    final todas = _listas.values.toList();
    _listas.clear();
    _soltar(todas);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final pantalla = MediaQuery.of(context).size;
    final k = math.min(pantalla.width * 0.92 / g.ancho, pantalla.height * 0.6 / g.alto);
    final im = _listas[_mostrado];
    return Center(
      child: GestureDetector(
        onTap: widget.alTocar,
        child: SizedBox(
          width: g.ancho * k,
          height: g.alto * k,
          child: im == null ? null : RawImage(image: im, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}
