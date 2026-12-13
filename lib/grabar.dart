import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'main.dart';

// Solo tu cuenta, y solo en llamadas con tu hijo
bool puedeGrabar(String con) => yo.toLowerCase() == 'juan' && con.toLowerCase() == 'mathias';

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
      estado = lista.isEmpty ? 'Todavía no hay grabaciones' : '';
    } catch (e) {
      estado = 'No se pudo cargar: $e';
    }
    if (mounted) setState(() {});
  }

  // 20261212-145944 -> 12/12/2026 14:59
  String fecha(String n) =>
      '${n.substring(6, 8)}/${n.substring(4, 6)}/${n.substring(0, 4)}  ${n.substring(9, 11)}:${n.substring(11, 13)}';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.video ? 'Videollamadas' : 'Llamadas')),
        body: ListView(children: [
          if (pendientes > 0) const ListTile(leading: CircularProgressIndicator(), title: Text('Subiendo grabación al NAS...')),
          if (estado.isNotEmpty) ListTile(title: Text(estado)),
          for (final n in lista.cast<String>())
            ListTile(
              leading: Icon(widget.video ? Icons.videocam : Icons.graphic_eq),
              title: Text(fecha(n)),
              trailing: const Icon(Icons.play_arrow),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VisorVideo({'url': '/api/grabaciones/ver/$n', 'name': '${widget.video ? 'Videollamada' : 'Llamada'} ${fecha(n)}'}))),
            ),
        ]),
      );
}
