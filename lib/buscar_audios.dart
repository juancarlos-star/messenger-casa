// Buscar dentro de las notas de voz.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'main.dart';

class BuscarAudios extends StatefulWidget {
  const BuscarAudios({super.key});
  @override
  State<BuscarAudios> createState() => _BuscarAudios();
}

class _BuscarAudios extends State<BuscarAudios> {
  final texto = TextEditingController();
  final jugador = AudioPlayer();
  List resultados = [];
  String estado = 'Escribe una palabra y pulsa la lupa.';

  @override
  void dispose() {
    jugador.dispose();
    super.dispose();
  }

  Future<void> buscar() async {
    final q = texto.text.trim();
    if (q.isEmpty) return;
    setState(() => estado = 'Buscando...');
    try {
      final r = await api('GET', 'buscar-audios?q=${Uri.encodeQueryComponent(q)}');
      if (!mounted) return;
      setState(() {
        resultados = r['resultados'] as List;
        final faltan = r['pendientes'] as int;
        estado = '${resultados.length} encontrado(s).'
            '${faltan > 0 ? '\nQuedan $faltan audios por transcribir. Espera un minuto y vuelve a buscar.' : ''}';
      });
    } catch (e) {
      if (mounted) setState(() => estado = '$e');
    }
  }

  Future<void> oir(Map m) async {
    try {
      final ruta = await bajar(m['file'] as Map);
      await jugador.stop();
      await jugador.play(DeviceFileSource(ruta));
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  String fecha(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String n(int v) => v.toString().padLeft(2, '0');
    return '${n(d.day)}/${n(d.month)}/${d.year} ${n(d.hour)}:${n(d.minute)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Buscar en audios'), actions: [
          if (yo.toLowerCase() == 'juan')
            TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BuscarLlamadas())), child: const Text('Llamadas')),
        ]),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              controller: texto,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => buscar(),
              decoration: InputDecoration(labelText: 'Palabra, por ejemplo cumpleaños', suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: buscar)),
            ),
            Padding(padding: const EdgeInsets.all(8), child: Text(estado)),
            for (final m in resultados)
              ListTile(
                leading: const Icon(Icons.play_circle, color: Colors.blue, size: 36),
                title: Text('${m['transcript']}', maxLines: 3, overflow: TextOverflow.ellipsis),
                subtitle: Text('${m['from'] == yo ? 'Tú' : m['from']} · ${fecha(m['created_at'] as int)}'),
                onTap: () => oir(m as Map),
              ),
          ]),
        ),
      );
}

class BuscarLlamadas extends StatefulWidget {
  const BuscarLlamadas({super.key});
  @override
  State<BuscarLlamadas> createState() => _BuscarLlamadas();
}

class _BuscarLlamadas extends State<BuscarLlamadas> {
  final texto = TextEditingController();
  List resultados = [];
  String estado = 'Escribe una palabra y pulsa la lupa.';
  VideoPlayerController? video;
  int turno = 0;

  @override
  void dispose() {
    turno++;
    video?.dispose();
    super.dispose();
  }

  Future<void> buscar() async {
    try {
      final r = await api('GET', 'buscar-llamadas?q=${Uri.encodeQueryComponent(texto.text.trim())}');
      if (!mounted) return;
      setState(() {
        resultados = r['resultados'] as List;
        final faltan = r['pendientes'] as int, mal = r['fallidas'] as int;
        estado = '${resultados.length} encontrado(s).'
            '${faltan > 0 ? '\nQuedan $faltan llamadas por transcribir. Vuelve a buscar más tarde.' : ''}'
            '${mal > 0 ? '\n$mal no se pudieron transcribir.' : ''}';
      });
    } catch (e) {
      if (mounted) setState(() => estado = '$e');
    }
  }

  /// Abre la grabación justo en el minuto encontrado.
  Future<void> abrir(String archivo, int minuto) async {
    final mio = ++turno;
    video?.dispose();
    setState(() => video = null);
    final c = VideoPlayerController.networkUrl(Uri.parse('https://$host/api/grabaciones/ver/$archivo'), httpHeaders: {'Authorization': 'Bearer $token'});
    try {
      await c.initialize();
      await c.seekTo(Duration(minutes: minuto));
      if (mio != turno || !mounted) {
        await c.dispose();
        return;
      }
      await c.play();
      setState(() => video = c);
    } catch (e) {
      await c.dispose();
      if (mounted) aviso(context, 'No se pudo abrir la grabación.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = video;
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar en llamadas')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          TextField(
            controller: texto,
            onSubmitted: (_) => buscar(),
            decoration: InputDecoration(labelText: 'Palabra', suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: buscar)),
          ),
          Padding(padding: const EdgeInsets.all(8), child: Text(estado)),
          if (c != null) ...[
            if (c.value.size.width > 0) SizedBox(height: 220, child: Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)))),
            VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 12)),
            IconButton(
              iconSize: 44,
              icon: const Icon(Icons.play_circle),
              onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
            ),
          ],
          for (final m in resultados)
            ListTile(
              leading: Text('min ${m['minuto']}'),
              title: Text('${m['texto']}', maxLines: 3, overflow: TextOverflow.ellipsis),
              subtitle: Text('${m['archivo']}'),
              onTap: () => abrir('${m['archivo']}', m['minuto'] as int),
            ),
        ]),
      ),
    );
  }
}
