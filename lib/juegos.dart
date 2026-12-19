import 'dart:async';
import 'package:flutter/material.dart';
import 'llamada.dart';
import 'main.dart';
import 'hojas.dart';

const _nombres = {'memoria': 'Memoria', 'damas': 'Damas', 'tres': 'Tres en raya'};
bool _abierto = false;

void _enviar(String con, String a, [Map? e]) => senal(con, {'k': 'juego', 'a': a, if (e != null) 'e': e});

Map<String, dynamic> _nuevo(String j, String a, String b) => {
      'j': j, 'p': [a, b], 't': a, 'fin': '',
      if (j == 'tres') 'b': List.filled(9, ''),
      if (j == 'damas') 'b': [for (var i = 0; i < 64; i++) (i ~/ 8 + i % 8).isOdd ? '' : i < 24 ? 'n' : i >= 40 ? 'b' : ''],
      if (j == 'memoria') 'b': ['🦓', '🐢', '🦛', '🌳', '🦁', '🐘', '🦒', '🐸', '🦜'].expand((c) => [c, c]).toList()..shuffle(),
      'vistas': <int>[], 'hechas': <int>[], 'pts': [0, 0], 'sigue': -1,
    };

const _subtitulos = {'memoria': 'Juega con tus contactos', 'damas': 'Partida clásica de damas', 'tres': 'Tres en línea rápido'};
const _iconosJuego = {'memoria': 'ic_juego_memoria', 'damas': 'ic_juego_damas', 'tres': 'ic_juego_tres'};

void menuJuegos(BuildContext c, String con) => hojaWlm(
      c,
      titulo: 'Juegos de Messenger',
      imagenTitulo: 'tit_juegos',
      colorTitulo: const Color(0xFF123F5E),
      filas: (hoja) {
        var sel = 0; // la fila marcada sigue al dedo, como el resaltado de Messenger
        return [
          StatefulBuilder(
            builder: (_, marcar) => Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, j) in _nombres.entries.indexed)
                FilaHoja(
                  _iconosJuego[j.key]!,
                  j.value,
                  () {
                    Navigator.pop(hoja);
                    final e = _nuevo(j.key, yo, con);
                    _enviar(con, 'invita', e);
                    Navigator.push(c, MaterialPageRoute(builder: (_) => Juego(con, e, false)));
                  },
                  subtitulo: _subtitulos[j.key],
                  grande: true,
                  resaltada: sel == i,
                  ultima: i == _nombres.length - 1,
                  alPresionar: () => marcar(() => sel = i),
                ),
            ]),
          ),
        ];
      },
    );

Future<void> invitacionJuego(String de, Map d) async {
  final c = nav.currentContext;
  if (d['a'] != 'invita' || c == null) return;
  if (_abierto || enLlamada) return _enviar(de, 'fin');
  final e = Map<String, dynamic>.from(d['e']);
  final si = await showDialog<bool>(
    context: c,
    builder: (x) => AlertDialog(
      title: Text('$de te invita a jugar ${_nombres[e['j']]}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Rechazar')),
        FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Jugar')),
      ],
    ),
  );
  if (si != true) return _enviar(de, 'fin');
  _enviar(de, 'acepta');
  nav.currentState?.push(MaterialPageRoute(builder: (_) => Juego(de, e, true)));
}

class Juego extends StatefulWidget {
  final String con;
  final Map<String, dynamic> inicial;
  final bool listo;
  const Juego(this.con, this.inicial, this.listo, {super.key});
  @override
  State<Juego> createState() => _Juego();
}

class _Juego extends State<Juego> {
  late Map<String, dynamic> e = widget.inicial;
  late bool listo = widget.listo, cerrado = false;
  int sel = -1;
  StreamSubscription? sub;

  int get mio => (e['p'] as List).indexOf(yo);
  bool get miTurno => listo && !cerrado && e['fin'] == '' && e['t'] == yo;
  List get b => e['b'] as List;

  @override
  void initState() {
    super.initState();
    _abierto = true;
    sub = eventos.stream.listen((m) {
      if (m['type'] != 'signal' || m['from'] != widget.con || m['data']['k'] != 'juego') return;
      final d = m['data'];
      setState(() {
        if (d['a'] == 'acepta') listo = true;
        if (d['a'] == 'fin') cerrado = true;
        if (d['a'] == 'estado') e = Map<String, dynamic>.from(d['e']);
      });
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    _abierto = false;
    if (!cerrado) _enviar(widget.con, 'fin');
    super.dispose();
  }

  void publicar() {
    setState(() {});
    _enviar(widget.con, 'estado', e);
  }

  void pasar() => e['t'] = (e['p'] as List)[1 - mio];

  // ---------- Tres en raya ----------
  void tocarTres(int i) {
    if (!miTurno || b[i] != '') return;
    b[i] = mio == 0 ? 'X' : 'O';
    const lineas = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]];
    if (lineas.any((l) => l.every((x) => b[x] == b[i]))) {
      e['fin'] = 'Gana $yo';
    } else if (!b.contains('')) {
      e['fin'] = 'Empate';
    } else {
      pasar();
    }
    publicar();
  }

  // ---------- Damas (las blancas son de quien invita) ----------
  bool esDe(String f, int j) => f.toLowerCase() == (j == 0 ? 'b' : 'n');

  // destino -> ficha comida (-1 si es un paso simple)
  Map<int, int> jugadas(int i) {
    final f = b[i] as String, r = <int, int>{};
    if (f == '') return r;
    final j = f.toLowerCase() == 'b' ? 0 : 1;
    final filas = f == f.toUpperCase() ? [-1, 1] : [j == 0 ? -1 : 1];
    for (final df in filas) {
      for (final dc in [-1, 1]) {
        var y = i ~/ 8 + df, x = i % 8 + dc;
        if (y < 0 || y > 7 || x < 0 || x > 7) continue;
        final m = y * 8 + x;
        if (b[m] == '') {
          r[m] = -1;
        } else if (!esDe(b[m], j)) {
          y += df;
          x += dc;
          if (y >= 0 && y < 8 && x >= 0 && x < 8 && b[y * 8 + x] == '') r[y * 8 + x] = m;
        }
      }
    }
    return r;
  }

  void tocarDamas(int i) {
    if (!miTurno) return;
    final sigue = e['sigue'] as int;
    if (sigue < 0 && esDe(b[i], mio)) return setState(() => sel = i);
    final desde = sigue >= 0 ? sigue : sel;
    if (desde < 0) return;
    final comida = jugadas(desde)[i];
    if (comida == null || (sigue >= 0 && comida < 0)) return;
    var f = b[desde] as String;
    final corona = f == f.toLowerCase() && i ~/ 8 == (mio == 0 ? 0 : 7);
    b[i] = corona ? f.toUpperCase() : f;
    b[desde] = '';
    if (comida >= 0) b[comida] = '';
    sel = -1;
    if (comida >= 0 && !corona && jugadas(i).values.any((v) => v >= 0)) {
      e['sigue'] = i; // puede seguir comiendo
      sel = i;
    } else {
      e['sigue'] = -1;
      pasar();
      if (!List.generate(64, (k) => k).any((k) => esDe(b[k], 1 - mio) && jugadas(k).isNotEmpty)) e['fin'] = 'Gana $yo';
    }
    publicar();
  }

  void soltarDamas(int desde, int hasta) {
    if (desde == hasta) return;
    final sigue = e['sigue'] as int;
    final comida = jugadas(desde)[hasta];
    if (!miTurno || comida == null || (sigue >= 0 && (desde != sigue || comida < 0))) return posicionMala();
    setState(() => sel = desde);
    tocarDamas(hasta);
  }

  void posicionMala() {
    setState(() => sel = -1);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Posición final indebida'), duration: Duration(seconds: 2)));
  }

  // ---------- Memoria ----------
  Future<void> tocarMemoria(int i) async {
    final v = e['vistas'] as List, h = e['hechas'] as List;
    if (!miTurno || v.length >= 2 || v.contains(i) || h.contains(i)) return;
    v.add(i);
    publicar();
    if (v.length < 2) return;
    final pareja = b[v[0]] == b[v[1]];
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted || cerrado) return;
    if (pareja) {
      h.addAll(v);
      e['pts'][mio]++;
      if (h.length == b.length) {
        final p = e['pts'] as List;
        e['fin'] = p[0] == p[1] ? 'Empate' : 'Gana ${e['p'][p[0] > p[1] ? 0 : 1]}';
      }
    } else {
      pasar();
    }
    v.clear();
    publicar();
  }

  Widget destino(int i, bool damas, Widget celda) => !damas
      ? celda
      : DragTarget<int>(onAcceptWithDetails: (d) => soltarDamas(d.data, i), builder: (_, __, ___) => SizedBox.expand(child: celda));

  Widget arrastrable(int i, Widget ficha) {
    if (!miTurno || !esDe(b[i], mio)) return ficha;
    return LayoutBuilder(
      builder: (_, c) => Draggable<int>(
        data: i,
        maxSimultaneousDrags: 1,
        onDragStarted: () => setState(() => sel = i),
        onDraggableCanceled: (_, __) => posicionMala(),
        feedback: SizedBox(width: c.maxWidth, height: c.maxHeight, child: Material(type: MaterialType.transparency, child: ficha)),
        childWhenDragging: const SizedBox(),
        child: SizedBox.expand(child: ficha),
      ),
    );
  }

  Widget tablero() {
    if (e['j'] == 'memoria') {
      return GridView.count(
        shrinkWrap: true, crossAxisCount: 3, childAspectRatio: 1.1, mainAxisSpacing: 8, crossAxisSpacing: 8,
        children: [
          for (var i = 0; i < b.length; i++)
            GestureDetector(
              onTap: () => tocarMemoria(i),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (e['vistas'] as List).contains(i) || (e['hechas'] as List).contains(i) ? Colors.white : const Color(0xFF2FA8D5),
                  border: Border.all(color: const Color(0xFFF5B21F), width: 3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FittedBox(
                  child: Text((e['vistas'] as List).contains(i) || (e['hechas'] as List).contains(i) ? b[i] : '?', style: const TextStyle(fontSize: 44, color: Colors.white)),
                ),
              ),
            ),
        ],
      );
    }
    final damas = e['j'] == 'damas';
    final n = damas ? 8 : 3;
    final pistas = damas && sel >= 0 ? jugadas(sel) : <int, int>{};
    return AspectRatio(
      aspectRatio: 1,
      child: GridView.count(
        crossAxisCount: n, physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero,
        children: [
          for (var k = 0; k < n * n; k++)
            Builder(builder: (_) {
              final i = damas && mio == 1 ? 63 - k : k; // cada uno ve sus fichas abajo
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: damas ? null : () => tocarTres(i),
                child: destino(i, damas, Container(
                  alignment: Alignment.center,
                  decoration: damas
                      ? BoxDecoration(
                          color: i == sel || pistas.containsKey(i)
                              ? const Color(0xFF8BC34A)
                              : (i ~/ 8 + i % 8).isEven ? const Color(0xFF7A3E17) : const Color(0xFFE3B45C))
                      : BoxDecoration(border: Border.all(color: Colors.black87, width: 2)),
                  child: damas
                      ? (b[i] == '' ? null : arrastrable(i, FractionallySizedBox(
                          widthFactor: .8, heightFactor: .8,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: '${b[i]}'.toLowerCase() == 'b' ? const Color(0xFFF0DCA8) : const Color(0xFF222222),
                              border: Border.all(color: Colors.grey, width: 3),
                            ),
                            child: b[i] == 'B' || b[i] == 'N' ? const Text('♛', style: TextStyle(fontSize: 22, color: Colors.amber)) : null,
                          ),
                        )))
                      : Text(b[i] == 'X' ? '✕' : b[i] == 'O' ? '◯' : '',
                          style: TextStyle(fontSize: 64, color: b[i] == 'X' ? Colors.red : const Color(0xFF8BC53F))),
                )),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aviso = cerrado
        ? '${widget.con} cerró o rechazó el juego'
        : !listo
            ? 'Esperando a ${widget.con}...'
            : e['fin'] != '' ? '${e['fin']}' : miTurno ? 'Tu turno' : 'Turno de ${widget.con}';
    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FD),
      appBar: AppBar(
        title: Text(_nombres[e['j']]!),
        automaticallyImplyLeading: false,
        actions: [IconButton(icon: const Icon(Icons.close), tooltip: 'Cerrar', onPressed: () => Navigator.pop(context))],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(children: [
            Text(aviso, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (e['j'] == 'memoria' && mio >= 0) Text('Tus parejas: ${e['pts'][mio]}  ·  ${widget.con}: ${e['pts'][1 - mio]}'),
            Expanded(child: Center(child: SingleChildScrollView(child: tablero()))),
          ]),
        ),
      ),
    );
  }
}
