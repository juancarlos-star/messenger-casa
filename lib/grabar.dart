import 'dart:io';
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

bool _subiendo = false;

// Sube por trozos al NAS; si se corta, continúa la próxima vez
Future<void> subirPendientes() async {
  if (_subiendo) return;
  _subiendo = true;
  try {
    final lista = (await _carpeta('pendientes')).listSync().whereType<File>().toList();
    for (final a in lista) {
      final nombre = a.path.split('/').last;
      final total = await a.length();
      var pos = (await api('GET', 'grabaciones/$nombre'))['size'] as int;
      final r = await a.open();
      try {
        while (pos >= 0 && pos < total) {
          await r.setPosition(pos);
          final trozo = await r.read(4 * 1024 * 1024);
          final fin = pos + trozo.length >= total;
          final res = await http.post(Uri.parse('https://$host/api/grabaciones/$nombre?offset=$pos${fin ? '&fin=1' : ''}'),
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
    // Sin conexión: se reintenta al abrir la app o en la próxima llamada
  } finally {
    _subiendo = false;
  }
}
