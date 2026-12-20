import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'main.dart';
import 'hojas.dart';

// Solo tu cuenta, en cualquier llamada y videollamada
bool puedeGrabar(String con) => yo.toLowerCase() == 'juan';

Future<Directory> _carpeta(String n) async =>
    Directory('${(await getApplicationDocumentsDirectory()).path}/$n').create(recursive: true);

// Graba dos archivos (tu voz/cámara y la suya); el NAS los une después
class Grabacion {
  final _grabadoras = <MediaRecorder>[];
  final _archivos = <String>[];

  Future<void> empezar(MediaStreamTrack? mio, MediaStreamTrack? suyo, bool video) async {
    final dir = (await _carpeta('grabando')).path;
    final f = DateTime.now().toIso8601String().replaceAll(RegExp(r'[-:]'), '').replaceFirst('T', '-').substring(0, 15);
    final base = '$f-${video ? 'video' : 'voz'}';
    for (final (quien, pista, canal) in [('yo', mio, RecorderAudioChannel.INPUT), ('el', suyo, RecorderAudioChannel.OUTPUT)]) {
      final ruta = '$dir/$base-$quien.${video ? 'mp4' : 'm4a'}';
      final g = MediaRecorder();
      await g.start(ruta, videoTrack: video ? pista : null, audioChannel: canal);
      _grabadoras.add(g);
      _archivos.add(ruta);
    }
  }

  Future<void> parar() async {
    for (final g in _grabadoras) {
      try {
        await g.stop();
      } catch (_) {}
    }
    final destino = (await _carpeta('pendientes')).path;
    for (final a in _archivos) {
      if (await File(a).exists()) await File(a).rename('$destino/${a.split('/').last}');
    }
    _grabadoras.clear();
    _archivos.clear();
    subirPendientes();
  }
}

// Grupo: g0 = tú; g1 = voz de todos + vídeo de uno; g2... = vídeo de los demás. El NAS las une.
class GrabacionGrupo {
  final _grabadoras = <MediaRecorder>[];
  final _archivos = <String>[];
  String _base = '';

  Future<void> empezar(MediaStreamTrack? mio, List<MediaStreamTrack> suyas, bool video) async {
    final dir = (await _carpeta('grabando')).path;
    final f = DateTime.now().toIso8601String().replaceAll(RegExp(r'[-:]'), '').replaceFirst('T', '-').substring(0, 15);
    _base = '$f-${video ? 'video' : 'voz'}';
    final pistas = <(MediaStreamTrack?, RecorderAudioChannel?)>[
      (video ? mio : null, RecorderAudioChannel.INPUT),
      (video && suyas.isNotEmpty ? suyas.first : null, RecorderAudioChannel.OUTPUT),
      if (video) for (final t in suyas.skip(1).take(4)) (t, null),
    ];
    for (var i = 0; i < pistas.length; i++) {
      final ruta = '$dir/$_base-g$i.${video ? 'mp4' : 'm4a'}';
      final g = MediaRecorder();
      await g.start(ruta, videoTrack: pistas[i].$1, audioChannel: pistas[i].$2);
      _grabadoras.add(g);
      _archivos.add(ruta);
    }
  }

  Future<void> parar() async {
    for (final g in _grabadoras) {
      try {
        await g.stop();
      } catch (_) {}
    }
    final destino = (await _carpeta('pendientes')).path;
    var hay = false;
    for (final a in _archivos) {
      if (await File(a).exists()) {
        await File(a).rename('$destino/${a.split('/').last}');
        hay = true;
      }
    }
    if (hay) await File('$destino/$_base.unir').writeAsString('');
    _grabadoras.clear();
    _archivos.clear();
    subirPendientes();
  }
}

bool _subiendo = false;

// Sube por trozos al NAS; si se corta, continúa la próxima vez
Future<void> subirPendientes() async {
  if (_subiendo) return;
  _subiendo = true;
  try {
    while (true) {
      final lista = (await _carpeta('pendientes')).listSync().whereType<File>().toList();
      if (lista.isEmpty) break;
      // Las órdenes de unir van al final, cuando ya se han subido todas las pistas
      int orden(File f) => f.path.endsWith('.unir') ? 1 : 0;
      lista.sort((x, y) => orden(x) != orden(y) ? orden(x) - orden(y) : x.path.compareTo(y.path));
      final a = lista.first;
      final nombre = a.path.split('/').last;
      if (nombre.endsWith('.unir')) {
        await api('POST', 'grabgrupo-unir/${nombre.replaceAll('.unir', '')}');
        await a.delete();
        continue;
      }
      final ruta = RegExp(r'-g\d\.').hasMatch(nombre) ? 'grabgrupo' : 'grabaciones';
      final total = await a.length();
      var pos = (await api('GET', '$ruta/$nombre'))['size'] as int;
      final r = await a.open();
      try {
        while (pos >= 0 && pos < total) {
          await r.setPosition(pos);
          final trozo = await r.read(1024 * 1024);
          final fin = pos + trozo.length >= total;
          final res = await http.post(Uri.parse('https://$host/api/$ruta/$nombre?offset=$pos${fin ? '&fin=1' : ''}'),
              headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/octet-stream'}, body: trozo);
          if (res.statusCode != 200) throw Exception(res.body);
          pos += trozo.length;
        }
      } finally {
        await r.close();
      }
      await a.delete();
    }
  } catch (_) {
    // Falló la conexión: reintenta solo en 15 segundos
    Timer(const Duration(seconds: 15), subirPendientes);
  } finally {
    _subiendo = false;
  }
}

void abrirGrabaciones(BuildContext c, bool video) {
  subirPendientes();
  Navigator.push(c, MaterialPageRoute(builder: (_) => Grabaciones(video)));
}

class Grabaciones extends StatefulWidget {
  final bool video;
  const Grabaciones(this.video, {super.key});
  @override
  State<Grabaciones> createState() => _Grabaciones();
}

class _Grabaciones extends State<Grabaciones> {
  List lista = [];
  int pendientes = 0;
  String estado = 'Cargando...';
  int sel = 0;
  Timer? reloj;

  @override
  void initState() {
    super.initState();
    cargar();
    reloj = Timer.periodic(const Duration(seconds: 10), (_) => cargar());
  }

  @override
  void dispose() {
    reloj?.cancel();
    super.dispose();
  }

  Future<void> cargar() async {
    try {
      final todo = await api('GET', 'grabaciones') as List;
      final p = (await _carpeta('pendientes')).listSync().length;
      lista = todo.where((n) => '$n'.contains(widget.video ? '-video' : '-voz')).toList();
      pendientes = p;
      estado = '';
    } catch (e) {
      estado = 'No se pudo cargar: $e';
    }
    if (mounted) setState(() {});
  }

  // 20261212-145944 -> 12/12/2026  14:59
  String fecha(String n) =>
      '${n.substring(6, 8)}/${n.substring(4, 6)}/${n.substring(0, 4)}  ${n.substring(9, 11)}:${n.substring(11, 13)}';

  void reproducir(String n) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => VisorVideo({'url': '/api/grabaciones/ver/$n', 'name': '${widget.video ? 'Videollamada' : 'Llamada'} ${fecha(n)}'})));

  Widget enlace(String t, VoidCallback f) => InkWell(
        onTap: f,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: const TextStyle(fontSize: 17, color: Color(0xFF1160A8)))),
      );

  Widget fila(int i, String n) {
    final marcada = sel == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => sel = i),
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: marcada
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFB7D3EA)),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEAF5FD), Color(0xFFD5E8F7)]),
              )
            : null,
        child: Row(children: [
          Image.asset(widget.video ? 'assets/imagenes/ic_grabar_video.png' : 'assets/imagenes/telefono.png', width: 46, height: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fecha(n), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF111111))),
              Row(children: [
                enlace('Reproducir', () => reproducir(n)),
                if (marcada) ...[
                  Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0xFF8FA6B6)),
                  enlace('Abrir carpeta', () => aviso(context, 'Las grabaciones se guardan en tu NAS, en la carpeta "grabaciones" del servidor.')),
                ],
              ]),
            ]),
          ),
          InkWell(
            onTap: () => reproducir(n),
            customBorder: const CircleBorder(),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF2F7F1F), width: 1.5),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9BE58B), Color(0xFF3FA52C)]),
              ),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 30),
            ),
          ),
        ]),
      ),
    );
  }

  Widget vacio() => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 14), children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFA9C4D9)),
            color: const Color(0xFFE2EEF8),
          ),
          child: Row(children: [
            Image.asset('assets/imagenes/aud_chat.png', width: 48, height: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Todavía no hay grabaciones', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Color(0xFF111111))),
                const SizedBox(height: 4),
                Text('Las grabaciones de ${widget.video ? 'video de tus videollamadas' : 'audio de tus llamadas'} aparecerán aquí.',
                    style: const TextStyle(fontSize: 17, color: Color(0xFF2F3B46))),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 40),
        Center(child: widget.video ? const Icon(Icons.videocam_outlined, size: 120, color: Color(0xFF8FA7B8)) : Image.asset('assets/imagenes/aud_ilus.png', width: 190)),
      ]);

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    final items = lista.cast<String>();
    final n = items.length;
    Widget contenido;
    if (estado.isNotEmpty) {
      contenido = Padding(padding: const EdgeInsets.all(20), child: Text(estado, style: const TextStyle(fontSize: 17, color: Color(0xFF2F3B46))));
    } else if (items.isEmpty) {
      contenido = vacio();
    } else {
      contenido = ListView(padding: const EdgeInsets.only(top: 4, bottom: 10), children: [
        for (var i = 0; i < items.length; i++) fila(i, items[i]),
      ]);
    }
    return Scaffold(
      backgroundColor: const Color(0xFFC5E3EB),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
            child: VentanaWlm(
              logo: v ? 'pf_logo_video' : 'pf_logo_llamadas',
              alCerrar: () => Navigator.pop(context),
              textoPie: pendientes > 0 ? 'Subiendo grabación al NAS...' : (n == 0 ? 'Sin grabaciones' : '$n ${n == 1 ? 'grabación guardada' : 'grabaciones guardadas'}'),
              cuerpo: Column(children: [
                CabeceraWlm(
                  cuadro: v ? CuadroWlm(Image.asset('assets/imagenes/ic_grabar_video.png')) : Image.asset('assets/imagenes/aud_head.png', width: 84, height: 84),
                  titulo: v ? 'Videollamadas' : 'Llamadas',
                  junto: v ? const Icon(Icons.videocam, size: 22, color: Color(0xFF3E6E96)) : const Icon(Icons.phone_in_talk, size: 22, color: Color(0xFF3E6E96)),
                  subtitulo: v ? 'Historial de grabaciones de videollamadas' : 'Historial de grabaciones de llamadas de voz',
                ),
                Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 14), color: const Color(0xFFC9DCE8)),
                Expanded(child: contenido),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
