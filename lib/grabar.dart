import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

// Solo tu cuenta, en cualquier llamada y videollamada
bool puedeGrabar(String con) => yo.toLowerCase() == 'juan';

Future<Directory> carpetaApp(String n) => _carpeta(n);

// Guarda con quién fue cada grabación (la clave es la fecha y hora del nombre del archivo)
Future<void> _anotarGrabacion(String sello, String con, List<String> participantes) async {
  if (con.isEmpty) return;
  try {
    final p = await SharedPreferences.getInstance();
    final m = jsonDecode(p.getString('grabmeta') ?? '{}') as Map<String, dynamic>;
    m[sello] = {'con': con, 'p': participantes};
    await p.setString('grabmeta', jsonEncode(m));
  } catch (_) {}
}

Future<Directory> _carpeta(String n) async =>
    Directory('${(await getApplicationDocumentsDirectory()).path}/$n').create(recursive: true);

// Graba dos archivos (tu voz/cámara y la suya); el NAS los une después
class Grabacion {
  String con = '';
  final _grabadoras = <MediaRecorder>[];
  final _archivos = <String>[];

  Future<void> empezar(MediaStreamTrack? mio, MediaStreamTrack? suyo, bool video) async {
    final dir = (await _carpeta('grabando')).path;
    final f = DateTime.now().toIso8601String().replaceAll(RegExp(r'[-:]'), '').replaceFirst('T', '-').substring(0, 15);
    final base = '$f-${video ? 'video' : 'voz'}';
    _anotarGrabacion(f, con, [con]);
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
  String con = '';
  List<String> participantes = [];
  final _grabadoras = <MediaRecorder>[];
  final _archivos = <String>[];
  String _base = '';

  Future<void> empezar(MediaStreamTrack? mio, List<MediaStreamTrack> suyas, bool video) async {
    final dir = (await _carpeta('grabando')).path;
    final f = DateTime.now().toIso8601String().replaceAll(RegExp(r'[-:]'), '').replaceFirst('T', '-').substring(0, 15);
    _base = '$f-${video ? 'video' : 'voz'}';
    _anotarGrabacion(f, con, participantes);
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

// Marca pequeña de grabación: tiempo y espacio ocupado
class MarcaRec extends StatefulWidget {
  const MarcaRec({super.key});
  @override
  State<MarcaRec> createState() => _MarcaRec();
}

class _MarcaRec extends State<MarcaRec> {
  final desde = DateTime.now();
  final tamanos = <String, int>{};
  Timer? reloj;

  @override
  void initState() {
    super.initState();
    reloj = Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        for (final n in ['grabando', 'pendientes']) {
          await for (final f in (await _carpeta(n)).list()) {
            if (f is! File) continue;
            final s = await f.stat();
            if (s.modified.isAfter(desde.subtract(const Duration(seconds: 2)))) tamanos[f.path.split('/').last] = s.size;
          }
        }
      } catch (_) {}
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = DateTime.now().difference(desde);
    final mb = tamanos.values.fold(0, (a, b) => a + b) / 1048576;
    final peso = mb >= 1024 ? '${(mb / 1024).toStringAsFixed(2)} GB' : '${mb.toStringAsFixed(1)} MB';
    final reloj = '${t.inMinutes.toString().padLeft(2, '0')}:${(t.inSeconds % 60).toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
      child: Text.rich(TextSpan(style: const TextStyle(color: Colors.white, fontSize: 11), children: [
        const TextSpan(text: '● REC ', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        TextSpan(text: '$reloj · $peso'),
      ])),
    );
  }
}
