import 'dart:async';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

// ---------- Guiños: animaciones con sonido, como en Windows Live Messenger ----------

class Guino {
  final String id, nombre;
  final int ms; // lo que dura entre animación y sonido
  final double ancho, alto; // tamaño original de la animación, en píxeles
  const Guino(this.id, this.nombre, this.ms, this.ancho, this.alto);

  String get animacion => 'assets/guinos/guino_$id.webp';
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

Future<void> sonarGuino(Guino g) async {
  await detenerSonidoGuino();
  final p = AudioPlayer();
  _sonidoGuino = p;
  p.onPlayerComplete.listen((_) {
    if (identical(_sonidoGuino, p)) _sonidoGuino = null;
    p.dispose().catchError((_) {});
  });
  try {
    await p.play(AssetSource(g.sonido));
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
class GuinoVista extends StatelessWidget {
  final Guino g;
  final int serie; // cambia en cada reproducción para que la animación empiece de cero
  final VoidCallback alTocar;
  const GuinoVista(this.g, this.serie, this.alTocar, {super.key});

  @override
  Widget build(BuildContext context) {
    final pantalla = MediaQuery.of(context).size;
    final k = math.min(pantalla.width * 0.92 / g.ancho, pantalla.height * 0.6 / g.alto);
    return Center(
      child: GestureDetector(
        onTap: alTocar,
        child: Image(
          key: ValueKey(serie),
          image: AssetImage(g.animacion),
          width: g.ancho * k,
          height: g.alto * k,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
