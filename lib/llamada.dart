import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'grabar.dart';
import 'invitar.dart';
import 'llamada_grupo.dart';
import 'juegos.dart';
import 'main.dart';
import 'permisos.dart';
import 'pizarra.dart';

final nav = GlobalKey<NavigatorState>();
final candidatos = <Map>[];
bool enLlamada = false;
final enPip = ValueNotifier<bool>(false); // la app está en la ventanita flotante
String ofertaActual = ''; // la oferta que ya está sonando (el servidor puede reenviarla al reconectar)

void senal(String para, Map datos) => canal?.sink.add(jsonEncode({'type': 'signal', 'to': para, 'data': datos}));

String quienLlama = '';
int generacion = 0; // cada pantalla de llamada lleva su número; solo la última puede reiniciar el estado
bool finLlamada = false, contestarYa = false, llamadaContestada = false;
DateTime ofertaHora = DateTime.now();

// Lo que se pulsó (Atender / Colgar) en la tarjeta de llamada de Android
Future<String> _respuestaNativa() async {
  try {
    return '${await nativo.invokeMethod('ajuste', 'respuesta') ?? ''}';
  } catch (_) {
    return '';
  }
}

// Aplica esa respuesta a la llamada que ya está sonando (al volver a abrir la app)
Future<void> revisarRespuesta() async {
  if (!enLlamada || ofertaActual.isEmpty) return;
  final r = await _respuestaNativa();
  if (r == 'ok') {
    contestarYa = true;
    eventos.add({'type': 'boton_contestar'});
    Future.delayed(const Duration(milliseconds: 900), () => eventos.add({'type': 'boton_contestar'}));
  } else if (r == 'no') {
    botonLlamada(false);
  }
}

class _ObservadorLlamada with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed) revisarRespuesta();
  }
}

// Espera a que la app esté delante: Android no deja usar micro y cámara desde segundo plano
Future<void> primerPlano() async {
  for (var i = 0; i < 60; i++) {
    final s = WidgetsBinding.instance.lifecycleState;
    if (s == null || s == AppLifecycleState.resumed) break;
    await Future.delayed(const Duration(milliseconds: 100));
  }
  await Future.delayed(const Duration(milliseconds: 300));
}

bool _leyendoRespuesta = false;

void botonLlamada(bool ok) {
  // Si todavía no ha llegado la llamada, lo pulsado queda guardado y se aplica cuando llegue
  if (!enLlamada || ofertaActual.isEmpty) return;
  _respuestaNativa(); // vacía lo guardado para que no afecte a la próxima llamada
  if (ok) {
    contestarYa = true;
    eventos.add({'type': 'boton_contestar'});
  } else {
    senal(quienLlama, {'k': 'end'});
    eventos.add({'type': 'signal', 'from': quienLlama, 'data': {'k': 'end'}});
    generacion++;
    enLlamada = false;
    ofertaActual = '';
    quitarVentana();
  }
}

void quitarVentana() => nativo.invokeMethod('quitarLlamada').catchError((_) => null);

void escucharLlamadas() {
  if (yo.toLowerCase() == 'juan') subirPendientes();
  WidgetsBinding.instance.addObserver(_ObservadorLlamada());
  eventos.stream.listen((e) async {
    if (e['type'] != 'signal') return;
    final d = e['data'] as Map;
    // Se apunta aquí porque la pantalla de llamada puede no estar creada todavía
    if (d['k'] == 'end' && e['from'] == quienLlama) {
      finLlamada = true;
      sonidoNativo('timbre_parar');
      quitarVentana();
      // La pantalla puede tardar en cerrarse si la app está en segundo plano (Android no dibuja);
      // el estado se libera ya para que la siguiente llamada no se rechace
      if (enLlamada && !llamadaContestada && ofertaActual.isNotEmpty) {
        generacion++;
        enLlamada = false;
        ofertaActual = '';
      }
    }
    if (d['k'] == 'ice') candidatos.add(d);
    if (d['k'] == 'juego') {
      invitacionJuego(e['from'], d);
      return;
    }
    if (d['k'] != 'offer') return;
    if (enLlamada) {
      if (d['sdp'] == ofertaActual) return; // la misma llamada reenviada: se ignora
      // Una pantalla de llamada vieja que nadie contestó (el móvil la dejó dormida en segundo plano)
      // no debe rechazar la llamada nueva: se cierra y se atiende la nueva
      final vieja = ofertaActual.isNotEmpty && !llamadaContestada && (finLlamada || DateTime.now().difference(ofertaHora).inSeconds > 30);
      if (!vieja) return senal(e['from'], {'k': 'end'});
      eventos.add({'type': 'cerrar_vieja'});
      await Future.delayed(const Duration(milliseconds: 700));
      if (enLlamada) return senal(e['from'], {'k': 'end'});
    }
    if (_leyendoRespuesta) return; // la misma llamada reenviada mientras se prepara
    ofertaActual = '${d['sdp']}';
    candidatos.clear();
    quienLlama = '${e['from']}';
    finLlamada = contestarYa = llamadaContestada = false;
    ofertaHora = DateTime.now();
    for (final t in [0, 1500, 4000]) {
      Future.delayed(Duration(milliseconds: t), () => nativo.invokeMethod('quitarNotis').catchError((_) => null));
    }
    final s = WidgetsBinding.instance.lifecycleState;
    if (s != null && s != AppLifecycleState.resumed) {
      nativo.invokeMethod('llamada', {'nombre': quienLlama, 'video': d['video'] == true}).catchError((_) => null);
    }
    // Si ya se pulsó Atender o Colgar en la tarjeta (app cerrada), se aplica a esta llamada
    _leyendoRespuesta = true;
    final r = await _respuestaNativa();
    _leyendoRespuesta = false;
    if (r == 'no') {
      senal(quienLlama, {'k': 'end'});
      finLlamada = true;
      ofertaActual = '';
      quitarVentana();
      return;
    }
    if (r == 'ok') contestarYa = true;
    abrir(e['from'], e['from'], d['video'] == true, d);
  });
}

void llamar(String para, String nombre, bool video) {
  if (enLlamada) return;
  candidatos.clear();
  abrir(para, nombre, video, null);
}

void abrir(String para, String nombre, bool video, Map? oferta) {
  enLlamada = true;
  final id = ++generacion;
  // Si la app acaba de arrancar con la llamada, se espera a que la pantalla esté lista
  void ir() {
    final n = nav.currentState;
    if (n == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ir());
      WidgetsBinding.instance.scheduleFrame();
      return;
    }
    n.push(MaterialPageRoute(builder: (_) => Llamada(para, nombre, video, oferta, id: id)));
  }

  ir();
}

class Llamada extends StatefulWidget {
  final String para, nombre;
  final bool video;
  final Map? oferta;
  final int id;
  const Llamada(this.para, this.nombre, this.video, this.oferta, {this.id = 0, super.key});
  @override
  State<Llamada> createState() => _Llamada();
}

class _Llamada extends State<Llamada> with WidgetsBindingObserver {
  bool vencida() => widget.oferta != null && !contestada && DateTime.now().difference(ofertaHora).inSeconds > 50;

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed && vencida()) colgar(false);
  }

  final local = RTCVideoRenderer(), remoto = RTCVideoRenderer();
  RTCPeerConnection? pc;
  MediaStream? medios;
  StreamSubscription? sub;
  Timer? timbre, limite, vigia;
  bool oculto = false;
  bool contestada = false, mudo = false, sinCamara = false, remotoListo = false, cerrada = false;
  String estado = '';
  Grabacion? grabacion;
  bool ocupadoGrab = false;
  MediaStream? pantalla; // mientras se comparte la pantalla
  bool ocupadoPantalla = false, pipPuesto = false;
  late final pizarra = DatosPizarra(widget.para);
  bool verPizarra = false;

  void cambioPip() {
    if (mounted) setState(() {});
  }

  // La ventanita solo vale con una videollamada conectada y sin compartir pantalla
  void ponerPip(bool v) {
    if (v == pipPuesto) return;
    pipPuesto = v;
    nativo.invokeMethod('pip_permitir', v).catchError((_) => null);
  }

  Future<RTCRtpSender?> emisorVideo() async {
    for (final s in await pc?.getSenders() ?? <RTCRtpSender>[]) {
      if (s.track?.kind == 'video') return s;
    }
    return null;
  }

  Future<void> compartirPantalla() async {
    if (ocupadoPantalla || cerrada) return;
    ocupadoPantalla = true;
    try {
      if (pantalla != null) {
        await dejarDeCompartir();
      } else {
        ponerPip(false);
        // Orden obligatorio en Android: permiso, servicio y captura
        if (await sinSonido(() => Helper.requestCapturePermission(fullScreenOnly: true))) {
          if (await nativo.invokeMethod('pantalla_iniciar') != true) throw 'Android no lo permitió';
          final nueva = await navigator.mediaDevices.getDisplayMedia({'video': true, 'audio': false});
          final emisor = await emisorVideo();
          if (cerrada || emisor == null) {
            await soltarPantalla(nueva);
          } else {
            await emisor.replaceTrack(nueva.getVideoTracks().first);
            pantalla = nueva;
            local.srcObject = nueva;
            // Todo lo que se ve en este móvil le llega al otro: se esconden los controles
            oculto = true;
            if (mounted) aviso(context, 'Toca dos veces para ver u ocultar los botones');
          }
        }
      }
    } catch (e) {
      final p = pantalla;
      pantalla = null;
      oculto = false;
      await soltarPantalla(p);
      if (mounted) aviso(context, 'No se pudo compartir la pantalla: $e');
    }
    ocupadoPantalla = false;
    if (mounted) setState(() {});
  }

  Future<void> dejarDeCompartir() async {
    final p = pantalla;
    pantalla = null;
    final camara = medios?.getVideoTracks() ?? [];
    final emisor = await emisorVideo();
    if (emisor != null && camara.isNotEmpty) await emisor.replaceTrack(camara.first);
    local.srcObject = medios;
    oculto = false;
    await soltarPantalla(p);
  }

  Future<void> soltarPantalla(MediaStream? p) async {
    for (final t in p?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await p?.dispose();
    await nativo.invokeMethod('pantalla_parar').catchError((_) => null);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    enPip.addListener(cambioPip);
    if (widget.oferta != null && (finLlamada || vencida())) {
      WidgetsBinding.instance.addPostFrameCallback((_) => colgar(false));
      return;
    }
    sub = eventos.stream.listen((e) async {
      if (cerrada) return; // una pantalla ya cerrada no reacciona a la llamada siguiente
      if (e['type'] == 'boton_contestar' && widget.oferta != null && !contestada) contestar();
      if (e['type'] == 'cerrar_vieja' && widget.oferta != null && !contestada) colgar(false);
      // Al reconectar, el servidor dice quién está llamando. Si dice que es otra persona, esta llamada ya no existe.
      // Si no dice nadie y la llamada es reciente, se espera: al reconectar justo al abrir la app no debe cortarse.
      if (e['type'] == 'hello' && widget.oferta != null && !contestada && e.containsKey('llamando') && e['llamando'] != widget.para) {
        final reciente = DateTime.now().difference(ofertaHora).inSeconds < 15;
        if (e['llamando'] != null || !reciente) colgar(false);
      }
      if (e['type'] != 'signal' || e['from'] != widget.para) return;
      final d = e['data'] as Map;
      if (d['k'] == 'end') colgar(false);
      if (d['k'] == 'pizarra' && widget.video && pizarra.recibir(d) && !verPizarra && mounted) {
        setState(() {
          verPizarra = true; // se abre sola cuando el otro empieza a dibujar
          if (pantalla == null) oculto = false;
        });
      }
      if (d['k'] == 'mover') pasarAGrupo('${d['g']}', widget.nombre);
      if (d['k'] == 'answer') {
        limite?.cancel();
        sonidoNativo('timbre_parar'); // ya contestaron: se acaba el tono de llamando
        await pc?.setRemoteDescription(RTCSessionDescription(d['sdp'], 'answer'));
        remotoListo = true;
        await vaciar();
      }
      if (d['k'] == 'ice') await vaciar();
    });
    limite = Timer(const Duration(seconds: 45), colgar);
    if (widget.oferta != null) {
      // Mientras suena se pregunta al servidor, por si el aviso de cuelgue se perdió
      vigia = Timer.periodic(const Duration(seconds: 3), (t) async {
        if (contestada || cerrada) return t.cancel();
        try {
          final r = await http.get(Uri.parse('https://$host/api/llamando'), headers: {'Authorization': 'Bearer $token'});
          if (r.statusCode == 200 && jsonDecode(r.body)['de'] != widget.para && !contestada) colgar(false);
        } catch (_) {}
      });
    }
    preparar();
  }

  Future<void> preparar() async {
    await local.initialize();
    await remoto.initialize();
    if (cerrada) return;
    if (widget.oferta != null && finLlamada) {
      colgar(false); // colgaron mientras se abría la pantalla: no se toca el timbre
      return;
    }
    if (widget.oferta == null) {
      estado = 'Llamando...';
      sonidoNativo('timbre_saliente'); // el que llama escucha el tono hasta que contesten
      await conectarMedios();
    } else {
      estado = widget.video ? 'Videollamada entrante' : 'Llamada entrante';
      sonidoNativo('timbre_entrante'); // el que recibe: galaxy bells por el altavoz
    }
    if (mounted) setState(() {});
    if (contestarYa && widget.oferta != null && !contestada) contestar();
  }

  Future<void> conectarMedios() async {
    try {
      final falta = await sinSonido(() => permisosLlamada(widget.video));
      if (falta != null) throw falta;
      // Si el servidor no da los servidores TURN, se intenta igualmente con uno público de Google
      List servidores = [{'urls': 'stun:stun.l.google.com:19302'}];
      try {
        servidores = (await api('GET', 'turn'))['iceServers'] as List;
      } catch (_) {}
      medios = await navigator.mediaDevices.getUserMedia({'audio': true, 'video': widget.video ? {'facingMode': 'user'} : false});
      if (cerrada) return soltar();
      local.srcObject = medios;
      final c = await createPeerConnection({'iceServers': servidores, 'sdpSemantics': 'unified-plan'});
      pc = c;
      for (final t in medios!.getTracks()) {
        await c.addTrack(t, medios!);
      }
      c.onIceCandidate = (i) => senal(widget.para, {'k': 'ice', 'c': i.candidate, 'm': i.sdpMid, 'l': i.sdpMLineIndex});
      c.onTrack = (ev) {
        if (mounted && ev.streams.isNotEmpty) setState(() => remoto.srcObject = ev.streams.first);
      };
      c.onConnectionState = (s) {
        if (!mounted) return;
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) setState(() => estado = 'Conectado');
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) setState(() => estado = 'No se pudo conectar');
      };
      await Helper.setSpeakerphoneOn(widget.video);
      if (widget.oferta == null) {
        final o = await c.createOffer();
        await c.setLocalDescription(o);
        senal(widget.para, {'k': 'offer', 'sdp': o.sdp, 'video': widget.video});
      } else {
        await c.setRemoteDescription(RTCSessionDescription(widget.oferta!['sdp'], 'offer'));
        remotoListo = true;
        final r = await c.createAnswer();
        await c.setLocalDescription(r);
        senal(widget.para, {'k': 'answer', 'sdp': r.sdp});
        await vaciar();
      }
    } catch (e) {
      // Se explica el motivo en una ventana (antes la llamada se cerraba sin decir nada)
      if (mounted && !cerrada) await errorLlamada(context, '$e');
      colgar();
    }
  }

  Future<void> vaciar() async {
    if (!remotoListo) return;
    while (candidatos.isNotEmpty) {
      final d = candidatos.removeAt(0);
      await pc?.addCandidate(RTCIceCandidate(d['c'], d['m'], d['l']));
    }
  }

  void contestar() {
    timbre?.cancel();
    limite?.cancel();
    setState(() {
      contestada = true;
      llamadaContestada = true;
      contestarYa = false;
      quitarVentana();
      estado = 'Conectando...';
    });
    // Primero se espera a tener la app delante; si no, el micrófono falla y la llamada se cierra
    primerPlano().then((_) {
      if (!cerrada) conectarMedios();
    });
  }

  // Botón de grabar: empieza o detiene, sin avisar al otro
  Future<void> grabar() async {
    if (ocupadoGrab || cerrada) return;
    ocupadoGrab = true;
    final g = grabacion;
    try {
      if (g != null) {
        grabacion = null;
        await g.parar();
      } else {
        final nueva = grabacion = Grabacion()..con = widget.nombre;
        final mias = medios?.getVideoTracks() ?? [];
        final suyas = remoto.srcObject?.getVideoTracks() ?? [];
        await nueva.empezar(mias.isEmpty ? null : mias.first, suyas.isEmpty ? null : suyas.first, widget.video);
      }
    } catch (e) {
      await grabacion?.parar();
      grabacion = null;
      if (mounted) aviso(context, 'No se pudo grabar: $e');
    }
    ocupadoGrab = false;
    if (mounted) setState(() {});
  }

  // La llamada de dos se convierte en llamada de grupo
  Future<void> pasarAGrupo(String g, String titulo) async {
    mudandose = g;
    await colgar(false);
    await Future.delayed(const Duration(milliseconds: 800));
    llamarGrupo(g, titulo, widget.video);
    mudandose = null;
  }

  Future<void> agregar() async {
    final cs = await elegirInvitados(context, {widget.para});
    if (cs == null || cs.isEmpty || !mounted || cerrada) return;
    try {
      final g = await api('POST', 'groups', {'members': [widget.para, for (final c in cs) c['username']]});
      senal(widget.para, {'k': 'mover', 'g': g['username']});
      await pasarAGrupo('${g['username']}', '${g['display_name']}');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> colgar([bool avisar = true]) async {
    if (cerrada) return;
    cerrada = true;
    quitarVentana();
    if (avisar) senal(widget.para, {'k': 'end'});
    // Se cierra la grabación antes de soltar cámara y micrófono
    while (ocupadoGrab) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await grabacion?.parar();
    grabacion = null;
    if (mounted) Navigator.of(context).removeRoute(ModalRoute.of(context)!);
  }

  void soltar() {
    if (pantalla != null) {
      soltarPantalla(pantalla);
      pantalla = null;
    }
    medios?.getTracks().forEach((t) => t.stop());
    medios?.dispose();
    pc?.close();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cerrada = true;
    enPip.removeListener(cambioPip);
    ponerPip(false);
    // Solo la pantalla más reciente reinicia el estado (una vieja que se cierra tarde no debe tocar la llamada nueva)
    if (widget.id == generacion) {
      enLlamada = false;
      llamadaContestada = false;
      ofertaActual = '';
      _respuestaNativa(); // lo pulsado en la tarjeta ya no vale
      sonidoNativo('timbre_parar');
    }
    sub?.cancel();
    timbre?.cancel();
    limite?.cancel();
    vigia?.cancel();
    soltar();
    local.dispose();
    remoto.dispose();
    pizarra.dispose();
    super.dispose();
  }

  Widget boton(IconData i, Color color, VoidCallback f) =>
      FloatingActionButton(heroTag: null, backgroundColor: color, foregroundColor: Colors.white, onPressed: f, child: Icon(i));

  @override
  Widget build(BuildContext context) {
    final entrante = widget.oferta != null && !contestada;
    ponerPip(widget.video && estado == 'Conectado' && pantalla == null && !ocupadoPantalla);
    // En la ventanita solo se ve a la otra persona
    if (enPip.value) return Scaffold(backgroundColor: Colors.black, body: RTCVideoView(remoto));
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D2B4E),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: verPizarra && pantalla == null ? null : () => setState(() => oculto = !oculto),
          child: SafeArea(
          child: Stack(children: [
            if (widget.video) Positioned.fill(child: RTCVideoView(remoto)),
            if (widget.video && medios != null && pantalla == null) Positioned(right: 12, top: 34, width: 100, height: 140, child: RTCVideoView(local, mirror: true)),
            if (verPizarra) Positioned(left: 8, right: 8, top: 70, bottom: 170, child: Pizarra(pizarra)),
            if (pantalla == null || !oculto) Positioned(left: 16, top: 16, child: Text('${widget.nombre}\n$estado', style: const TextStyle(color: Colors.white, fontSize: 18))),
            if (grabacion != null)
              Positioned(right: 8, top: 8, child: Visibility(visible: !oculto, maintainState: true, child: const MarcaRec())),
            if (entrante || !oculto) Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Wrap(alignment: WrapAlignment.spaceEvenly, spacing: 8, runSpacing: 12, children: [
                if (entrante) boton(Icons.call, Colors.green, contestar),
                if (!entrante)
                  boton(mudo ? Icons.mic_off : Icons.mic, Colors.blueGrey, () {
                    setState(() => mudo = !mudo);
                    medios?.getAudioTracks().forEach((t) => t.enabled = !mudo);
                  }),
                if (!entrante && widget.video)
                  boton(sinCamara ? Icons.videocam_off : Icons.videocam, Colors.blueGrey, () {
                    setState(() => sinCamara = !sinCamara);
                    medios?.getVideoTracks().forEach((t) => t.enabled = !sinCamara);
                  }),
                if (!entrante && widget.video)
                  boton(Icons.cameraswitch, Colors.blueGrey, () {
                    final v = medios?.getVideoTracks() ?? [];
                    if (v.isNotEmpty) Helper.switchCamera(v.first);
                  }),
                if (!entrante && widget.video && estado == 'Conectado')
                  boton(pantalla != null ? Icons.stop_screen_share : Icons.screen_share, pantalla != null ? Colors.orange : Colors.blueGrey, compartirPantalla),
                if (!entrante && widget.video && estado == 'Conectado')
                  boton(Icons.draw, verPizarra ? Colors.orange : Colors.blueGrey, () => setState(() => verPizarra = !verPizarra)),
                if (!entrante && estado == 'Conectado' && puedeGrabar(widget.para))
                  boton(grabacion != null ? Icons.stop : Icons.fiber_manual_record, grabacion != null ? Colors.red.shade900 : Colors.blueGrey, grabar),
                if (!entrante && estado == 'Conectado') boton(Icons.person_add, Colors.blue, agregar),
                boton(Icons.call_end, Colors.red, colgar),
              ]),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}
