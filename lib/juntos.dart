// Ver juntos y Música a la vez: se reproduce a la vez en los dos móviles.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'main.dart';

/// "Enviado el 27/12/2026 a las 18:05"
String _enviado(dynamic ms) {
  if (ms is! int) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String dos(int n) => n.toString().padLeft(2, '0');
  return 'Enviado el ${dos(d.day)}/${dos(d.month)}/${d.year} a las ${dos(d.hour)}:${dos(d.minute)}';
}

class Juntos extends StatefulWidget {
  final bool musica;
  const Juntos({super.key, this.musica = false});
  @override
  State<Juntos> createState() => _Juntos();
}

class _Juntos extends State<Juntos> {
  List contactos = [], lista = [];
  String? con;
  int? id;
  VideoPlayerController? video;
  StreamSubscription? sub;
  int turno = 0;

  @override
  void initState() {
    super.initState();
    api('GET', 'contacts').then((c) {
      if (mounted) setState(() => contactos = c as List);
    }).catchError((e) {
      if (mounted) aviso(context, e);
    });
    sub = eventos.stream.listen((e) {
      if (e['type'] == 'juntos' && e['de'] == con) poner(e['id'] as int, (e['pos'] as num).toInt(), e['play'] == true);
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    video?.dispose();
    super.dispose();
  }

  Future<void> elegirContacto(String u) async {
    turno++;
    final anterior = video;
    setState(() {
      con = u;
      lista = [];
      id = null;
      video = null;
    });
    anterior?.dispose();
    await recargar();
  }

  Future<void> recargar() async {
    try {
      final r = await api('GET', 'messages/$con?limit=200') as List;
      final tipo = widget.musica ? 'audio' : 'video';
      if (mounted) setState(() => lista = r.reversed.where((m) => m['type'] == tipo && m['file'] != null && !'${m['file']['name']}'.startsWith('nota_de_voz')).toList());
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  /// Carga el archivo si hace falta y lo coloca en la posición indicada.
  Future<void> poner(int nuevo, int pos, bool play) async {
    final mio = ++turno;
    try {
      if (!lista.any((m) => m['id'] == nuevo)) await recargar();
      final m = lista.where((m) => m['id'] == nuevo);
      if (m.isEmpty || mio != turno || !mounted) return;
      var c = video;
      if (id != nuevo || c == null) {
        final otro = VideoPlayerController.networkUrl(Uri.parse('https://$host${m.first['file']['url']}'), httpHeaders: {'Authorization': 'Bearer $token'});
        await otro.initialize();
        if (mio != turno || !mounted) {
          await otro.dispose();
          return;
        }
        final anterior = video;
        setState(() {
          video = otro;
          id = nuevo;
        });
        anterior?.dispose();
        c = otro;
      }
      await c.seekTo(Duration(milliseconds: pos));
      play ? await c.play() : await c.pause();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo reproducir: $e');
    }
  }

  /// Lo que hago yo se aplica aquí y se envía al otro.
  Future<void> mandar(int cual, int pos, bool play) async {
    poner(cual, pos, play);
    try {
      await api('POST', 'juntos/$con', {'id': cual, 'pos': pos, 'play': play});
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = video;
    return Scaffold(
      appBar: AppBar(title: Text(widget.musica ? 'Música a la vez' : 'Ver juntos')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const Text('Los dos tenéis que abrir esta pantalla y elegiros el uno al otro.'),
          Wrap(spacing: 8, children: [
            for (final x in contactos)
              ChoiceChip(label: Text('${x['display_name']}'), selected: con == x['username'], onSelected: (_) => elegirContacto('${x['username']}')),
          ]),
          if (c != null) ...[
            if (!widget.musica) AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
            VideoProgressIndicator(c, allowScrubbing: false, padding: const EdgeInsets.symmetric(vertical: 12)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(icon: const Icon(Icons.replay_10), onPressed: () => mandar(id!, (c.value.position.inMilliseconds - 10000).clamp(0, c.value.duration.inMilliseconds).toInt(), c.value.isPlaying)),
              IconButton(iconSize: 48, icon: Icon(c.value.isPlaying ? Icons.pause_circle : Icons.play_circle), onPressed: () => mandar(id!, c.value.position.inMilliseconds, !c.value.isPlaying)),
              IconButton(icon: const Icon(Icons.forward_10), onPressed: () => mandar(id!, (c.value.position.inMilliseconds + 10000).clamp(0, c.value.duration.inMilliseconds).toInt(), c.value.isPlaying)),
              IconButton(icon: const Icon(Icons.sync), onPressed: () => mandar(id!, c.value.position.inMilliseconds, c.value.isPlaying)),
            ]),
          ],
          if (con != null && lista.isEmpty) Text('No hay ${widget.musica ? 'canciones' : 'vídeos'} en este chat. Envía uno por el chat y vuelve.'),
          for (final m in lista)
            ListTile(
              leading: Icon(widget.musica ? Icons.music_note : Icons.movie),
              title: Text('${m['file']['name']}'),
              subtitle: Text(_enviado(m['created_at'])),
              selected: m['id'] == id,
              onTap: () => mandar(m['id'] as int, 0, true),
            ),
        ]),
      ),
    );
  }
}
