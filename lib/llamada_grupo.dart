import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'grabar.dart';
import 'invitar.dart';
import 'llamada.dart';
import 'main.dart';
import 'permisos.dart';

final _rechazadas = <String>{};
String? mudandose; // grupo al que se está pasando desde una llamada de dos

void _sala(String accion, String grupo, [Map<String, dynamic> mas = const {}]) =>
    canal?.sink.add(jsonEncode({'type': 'call', 'action': accion, 'group': grupo, ...mas}));

void escucharLlamadasGrupo() {
  eventos.stream.listen((e) {
    if (e['type'] != 'call') return;
    final g = '${e['group']}';
    if (e['action'] == 'end') _rechazadas.remove(g);
    if (e['action'] == 'ring' && !enLlamada && mudandose != g && !_rechazadas.contains(g)) {
      llamarGrupo(g, '${e['from_name']}', e['video'] == true, entrante: true);
    }
  });
}

/// Inicia una llamada de grupo o entra en la que ya esté en marcha.
void llamarGrupo(String grupo, String titulo, bool video, {bool entrante = false}) {
  if (enLlamada) return;
  enLlamada = true;
  final id = ++generacion;
  nav.currentState?.push(MaterialPageRoute(builder: (_) => LlamadaGrupo(grupo, titulo, video, entrante, id: id)));
}

class _Par {
  String nombre;
  RTCPeerConnection? pc;
  final vista = RTCVideoRenderer();
  final hielo = <Map>[];
  bool listo = false, conVista = false, cerrado = false;
  _Par(this.nombre);

  Future<void> vaciar() async {
    if (!listo) return;
    while (hielo.isNotEmpty) {
      final d = hielo.removeAt(0);
      await pc?.addCandidate(RTCIceCandidate(d['c'], d['m'], d['l']));
    }
  }

  Future<void> cerrar() async {
    cerrado = true;
    await pc?.close();
    if (conVista) {
      vista.srcObject = null;
      await vista.dispose();
    }
  }
}

class LlamadaGrupo extends StatefulWidget {
  final String grupo, titulo;
  final bool video, entrante;
  final int id;
  const LlamadaGrupo(this.grupo, this.titulo, this.video, this.entrante, {this.id = 0, super.key});
  @override
  State<LlamadaGrupo> createState() => _LlamadaGrupo();
}

class _LlamadaGrupo extends State<LlamadaGrupo> {
  final local = RTCVideoRenderer();
  final pares = <String, _Par>{};
  MediaStream? medios;
  List ice = [];
  StreamSubscription? sub;
  Timer? timbre, limite, reajuste;
  late bool video = widget.video;
  bool unido = false, mudo = false, sinCamara = false, altavoz = true, cerrada = false, huboAlguien = false;
  bool oculto = false;
  bool quiereGrabar = false, grabaOtro = false, localListo = false;
  GrabacionGrupo? grabacion;
  Future<void> cola = Future.value(); // la grabación se empieza y se para de una en una

  bool get soyJuan => yo.toLowerCase() == 'juan';

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen(recibir);
    limite = Timer(Duration(seconds: widget.entrante ? 45 : 60), () {
      if (!huboAlguien) colgar();
    });
    if (widget.entrante) {
      sonidoNativo('timbre_entrante'); // galaxy bells por el altavoz hasta contestar o colgar
    } else {
      sonidoNativo('timbre_saliente'); // el que llama escucha el tono hasta que entre alguien
      unirse();
    }
  }

  void alguien() {
    if (!huboAlguien) sonidoNativo('timbre_parar');
    huboAlguien = true;
  }

  Future<void> unirse() async {
    timbre?.cancel();
    if (widget.entrante) sonidoNativo('timbre_parar');
    setState(() => unido = true);
    try {
      await local.initialize();
      localListo = true;
      final falta = await sinSonido(() => permisosLlamada(video));
      if (falta != null) throw falta;
      try {
        ice = (await api('GET', 'turn'))['iceServers'];
      } catch (_) {
        ice = [{'urls': 'stun:stun.l.google.com:19302'}];
      }
      medios = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': video ? {'facingMode': 'user', 'width': 480, 'height': 640, 'frameRate': 20} : false
      });
      if (cerrada) return soltar();
      local.srcObject = medios;
      await Helper.setSpeakerphoneOn(altavoz);
      _sala('join', widget.grupo, {'video': video});
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted && !cerrada) await errorLlamada(context, '$e');
      colgar();
    }
  }

  Future<RTCPeerConnection> conectar(String u, _Par p) async {
    if (!p.conVista) await p.vista.initialize();
    p.conVista = true;
    final c = await createPeerConnection({'iceServers': ice, 'sdpSemantics': 'unified-plan'});
    p.pc = c;
    for (final t in medios!.getTracks()) {
      await c.addTrack(t, medios!);
    }
    c.onIceCandidate = (i) => senal(u, {'k': 'gice', 'g': widget.grupo, 'c': i.candidate, 'm': i.sdpMid, 'l': i.sdpMLineIndex});
    c.onTrack = (ev) {
      if (!mounted || p.cerrado || ev.streams.isEmpty) return;
      setState(() => p.vista.srcObject = ev.streams.first);
      if (quiereGrabar) reajustar();
    };
    return c;
  }

  Future<void> recibir(Map<String, dynamic> e) async {
    if (cerrada) return;
    if (e['type'] == 'hello' && unido && medios != null) {
      // Se cortó la conexión: se vuelve a entrar en la llamada
      for (final u in pares.keys.toList()) {
        quitar(u);
      }
      _sala('join', widget.grupo, {'video': video});
    } else if (e['type'] == 'call' && e['group'] == widget.grupo) {
      final a = e['action'];
      if (a == 'peers') {
        setState(() => grabaOtro = e['rec'] == true);
        for (final x in (e['peers'] as List)) {
          final u = '${x['user']}';
          final p = pares[u] = _Par('${x['name']}');
          alguien();
          final c = await conectar(u, p);
          final o = await c.createOffer();
          await c.setLocalDescription(o);
          senal(u, {'k': 'goffer', 'g': widget.grupo, 'sdp': o.sdp, 'name': miNombre});
        }
        if (mounted) setState(() {});
      } else if (a == 'joined') {
        alguien();
        setState(() => pares.putIfAbsent('${e['user']}', () => _Par('${e['name']}')));
      } else if (a == 'left') {
        quitar('${e['user']}');
        if (pares.isEmpty && huboAlguien) colgar();
      } else if (a == 'rec') {
        setState(() => grabaOtro = e['on'] == true);
      } else if (a == 'full') {
        aviso(context, '${e['error']}');
        colgar();
      } else if (a == 'end' && !unido) {
        colgar();
      }
    } else if (e['type'] == 'signal' && unido && e['data']['g'] == widget.grupo) {
      final u = '${e['from']}';
      final d = e['data'] as Map;
      final p = pares.putIfAbsent(u, () => _Par('${d['name'] ?? u}'));
      if (d['k'] == 'goffer') {
        alguien();
        // Si esa persona vuelve a entrar, se descarta su conexión anterior
        if (p.pc != null) await p.pc!.close();
        p.listo = false;
        final c = await conectar(u, p);
        await c.setRemoteDescription(RTCSessionDescription(d['sdp'], 'offer'));
        p.listo = true;
        final r = await c.createAnswer();
        await c.setLocalDescription(r);
        senal(u, {'k': 'ganswer', 'g': widget.grupo, 'sdp': r.sdp});
        await p.vaciar();
      } else if (d['k'] == 'ganswer') {
        await p.pc?.setRemoteDescription(RTCSessionDescription(d['sdp'], 'answer'));
        p.listo = true;
        await p.vaciar();
      } else if (d['k'] == 'gice') {
        p.hielo.add(d);
        await p.vaciar();
      }
    }
  }

  void quitar(String u) {
    final p = pares.remove(u);
    if (p == null) return;
    setState(() {});
    // Primero se cierra la grabación, después la conexión de quien se ha ido
    cola = cola.then((_) async {
      await pararGrabacion();
      await p.cerrar();
    }).catchError((_) {});
    if (quiereGrabar) reajustar();
  }

  Future<void> pararGrabacion() async {
    final g = grabacion;
    grabacion = null;
    await g?.parar();
  }

  // Al entrar o salir alguien se empieza un archivo nuevo con todos los presentes
  void reajustar() {
    reajuste?.cancel();
    reajuste = Timer(const Duration(seconds: 2), () {
      cola = cola.then((_) async {
        await pararGrabacion();
        if (!quiereGrabar || cerrada) return;
        final suyas = [for (final p in pares.values) ...?p.vista.srcObject?.getVideoTracks()];
        final mias = medios?.getVideoTracks() ?? [];
        final g = grabacion = GrabacionGrupo()
          ..con = widget.titulo
          ..participantes = [for (final p in pares.values) p.nombre];
        await g.empezar(mias.isEmpty ? null : mias.first, suyas, video);
      }).catchError((e) async {
        await pararGrabacion();
        quiereGrabar = false;
        _sala('rec', widget.grupo, {'on': false});
        if (mounted) {
          setState(() {});
          aviso(context, 'No se pudo grabar: $e');
        }
      });
    });
  }

  void alternarGrabacion() {
    setState(() => quiereGrabar = !quiereGrabar);
    _sala('rec', widget.grupo, {'on': quiereGrabar});
    if (quiereGrabar) {
      reajustar();
    } else {
      reajuste?.cancel();
      cola = cola.then((_) => pararGrabacion()).catchError((_) {});
    }
  }

  Future<void> agregar() async {
    final cs = await elegirInvitados(context, pares.keys.toSet());
    if (cs == null || cs.isEmpty || !mounted || cerrada) return;
    try {
      for (final c in cs) {
        await api('POST', 'groups/${widget.grupo}/members', {'username': c['username']});
        _sala('ring', widget.grupo, {'to': c['username']});
      }
      if (mounted) aviso(context, cs.length == 1 ? 'Llamando a ${cs.first['display_name']}...' : 'Llamando a ${cs.length} contactos...');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> colgar() async {
    if (cerrada) return;
    cerrada = true;
    reajuste?.cancel();
    if (widget.id == generacion) sonidoNativo('timbre_parar');
    if (!unido) _rechazadas.add(widget.grupo);
    await cola;
    await pararGrabacion();
    if (unido) _sala('leave', widget.grupo);
    if (mounted) Navigator.of(context).removeRoute(ModalRoute.of(context)!);
    // En segundo plano la pantalla tarda en cerrarse: el estado se libera ya para la llamada siguiente
    if (widget.id == generacion) {
      generacion++;
      enLlamada = false;
    }
  }

  void soltar() {
    medios?.getTracks().forEach((t) => t.stop());
    medios?.dispose();
  }

  @override
  void dispose() {
    cerrada = true;
    if (widget.id == generacion) {
      enLlamada = false;
      sonidoNativo('timbre_parar');
    }
    sub?.cancel();
    timbre?.cancel();
    limite?.cancel();
    reajuste?.cancel();
    for (final p in pares.values) {
      p.cerrar();
    }
    soltar();
    if (localListo) local.dispose();
    super.dispose();
  }

  Widget boton(IconData i, Color color, String ayuda, VoidCallback f) =>
      FloatingActionButton.small(heroTag: null, tooltip: ayuda, backgroundColor: color, foregroundColor: Colors.white, onPressed: f, child: Icon(i));

  Widget cuadro(_Par p) => Container(
        margin: const EdgeInsets.all(2),
        color: const Color(0xFF16406E),
        child: Stack(fit: StackFit.expand, children: [
          if (video && p.conVista)
            RTCVideoView(p.vista, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
          else
            const Icon(Icons.person, size: 64, color: Colors.white54),
          Positioned(left: 6, bottom: 4, child: Text(p.nombre, style: const TextStyle(color: Colors.white, shadows: [Shadow(blurRadius: 4)]))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final l = pares.values.toList();
    final columnas = l.length <= 2 ? 1 : 2;
    final filas = l.isEmpty ? 1 : (l.length / columnas).ceil();
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D2B4E),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: () => setState(() => oculto = !oculto),
          child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                  !unido
                      ? '${widget.titulo}\n${video ? 'Videollamada' : 'Llamada'} de grupo entrante'
                      : '${video ? 'Videollamada' : 'Llamada'} de grupo · ${l.length + 1} personas',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 17)),
            ),
            if (quiereGrabar)
              Align(alignment: Alignment.centerRight, child: Visibility(visible: !oculto, maintainState: true, child: const MarcaRec()))
            else if (grabaOtro)
              const Text('● Juan está grabando la llamada', style: TextStyle(color: Color(0xFFFF6B5E))),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: l.isEmpty
                      ? Center(child: Text(unido ? 'Esperando a los demás...' : '', style: const TextStyle(color: Colors.white70)))
                      : LayoutBuilder(
                          builder: (_, caja) => GridView.count(
                              crossAxisCount: columnas,
                              childAspectRatio: (caja.maxWidth / columnas) / (caja.maxHeight / filas),
                              children: [for (final p in l) cuadro(p)])),
                ),
                if (video && medios != null) Positioned(right: 8, top: 8, width: 90, height: 120, child: RTCVideoView(local, mirror: true)),
              ]),
            ),
            if (!unido || !oculto) Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                if (!unido) boton(Icons.call, Colors.green, 'Contestar', unirse),
                if (unido) ...[
                  boton(mudo ? Icons.mic_off : Icons.mic, Colors.blueGrey, 'Micrófono', () {
                    setState(() => mudo = !mudo);
                    medios?.getAudioTracks().forEach((t) => t.enabled = !mudo);
                  }),
                  boton(altavoz ? Icons.volume_up : Icons.hearing, Colors.blueGrey, 'Altavoz', () {
                    setState(() => altavoz = !altavoz);
                    Helper.setSpeakerphoneOn(altavoz);
                  }),
                  if (video) ...[
                    boton(sinCamara ? Icons.videocam_off : Icons.videocam, Colors.blueGrey, 'Cámara', () {
                      setState(() => sinCamara = !sinCamara);
                      medios?.getVideoTracks().forEach((t) => t.enabled = !sinCamara);
                    }),
                    boton(Icons.cameraswitch, Colors.blueGrey, 'Girar cámara', () {
                      final v = medios?.getVideoTracks() ?? [];
                      if (v.isNotEmpty) Helper.switchCamera(v.first);
                    }),
                  ],
                  boton(Icons.person_add, Colors.blue, 'Añadir persona', agregar),
                  if (soyJuan && l.isNotEmpty)
                    boton(quiereGrabar ? Icons.stop : Icons.fiber_manual_record, quiereGrabar ? Colors.red.shade900 : Colors.blueGrey, 'Grabar', alternarGrabacion),
                ],
                boton(Icons.call_end, Colors.red, 'Colgar', colgar),
              ]),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}
