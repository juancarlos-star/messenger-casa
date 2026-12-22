import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'main.dart';

// Álbum familiar: las fotos se guardan en el NAS y las ven todos
class Album extends StatefulWidget {
  const Album({super.key});
  @override
  State<Album> createState() => _Album();
}

class _Album extends State<Album> {
  List fotos = [];
  String progreso = '';
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (e['type'] == 'album' || e['type'] == 'hello') cargar();
    });
    cargar();
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'album') as List;
      if (mounted) setState(() => fotos = r);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> subir(bool camara) async {
    try {
      final lista = await sinSonido(() async {
        if (!camara) return ImagePicker().pickMultipleMedia(maxWidth: 2560, maxHeight: 2560, imageQuality: 88);
        final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2560, maxHeight: 2560, imageQuality: 88);
        return [if (x != null) x];
      });
      for (var i = 0; i < lista.length; i++) {
        if (mounted) setState(() => progreso = 'Subiendo ${i + 1} de ${lista.length}…');
        if (await lista[i].length() > maxMb * 1024 * 1024) throw '${lista[i].name} pasa de $maxMb MB.';
        await subirArchivo('POST', 'album', lista[i].path, lista[i].name);
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => progreso = '');
    await cargar();
  }

  Future<void> grabarVideo() async {
    try {
      final x = await sinSonido(() => ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: const Duration(minutes: 3)));
      if (x == null) return;
      if (await x.length() > maxMb * 1024 * 1024) throw 'El vídeo pasa de $maxMb MB.';
      if (mounted) setState(() => progreso = 'Subiendo el vídeo…');
      await subirArchivo('POST', 'album', x.path, x.name);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => progreso = '');
    await cargar();
  }

  String fecha(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget imagen(Map f, String tipo, BoxFit ajuste) => Image.network('https://$host/api/album/${f['id']}/$tipo',
      headers: {'Authorization': 'Bearer $token'},
      fit: ajuste,
      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.grey));

  Future<void> ver(Map f) async {
    if (f['video'] == true) {
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => VisorVideo({'url': '/api/album/${f['id']}/foto', 'name': '${f['por']} · ${fecha(f['at'])}'})));
      return;
    }
    final borrar = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (c) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text('${f['por']} · ${fecha(f['at'])}', style: const TextStyle(fontSize: 16)),
            actions: [if (f['mia'] == true) IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => Navigator.pop(c, true))],
          ),
          body: SafeArea(child: InteractiveViewer(maxScale: 5, child: Center(child: imagen(f, 'foto', BoxFit.contain)))),
        ),
      ),
    );
    if (borrar == true) await eliminar(f);
  }

  Future<void> eliminar(Map f) async {
    if (!mounted) return;
    final seguro = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar para todos?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (seguro != true) return;
    try {
      await api('DELETE', 'album/${f['id']}');
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Álbum familiar')),
        body: SafeArea(
          child: Column(children: [
            if (progreso.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(progreso)),
            Expanded(
              child: fotos.isEmpty
                  ? const Center(child: Text('Todavía no hay fotos ni vídeos'))
                  : GridView.builder(
                      padding: const EdgeInsets.all(3),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 3, crossAxisSpacing: 3),
                      itemCount: fotos.length,
                      itemBuilder: (_, i) => GestureDetector(
                        key: ValueKey(fotos[i]['id']),
                        onTap: () => ver(fotos[i]),
                        onLongPress: fotos[i]['mia'] == true ? () => eliminar(fotos[i]) : null,
                        child: fotos[i]['video'] == true
                            ? Stack(fit: StackFit.expand, children: [
                                imagen(fotos[i], 'mini', BoxFit.cover),
                                const Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 40)),
                              ])
                            : imagen(fotos[i], 'mini', BoxFit.cover),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(alignment: WrapAlignment.center, runSpacing: 4, children: [
                FilledButton.icon(
                    onPressed: progreso.isEmpty ? () => subir(false) : null, icon: const Icon(Icons.photo_library), label: const Text('Subir')),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                    onPressed: progreso.isEmpty ? () => subir(true) : null, icon: const Icon(Icons.photo_camera), label: const Text('Foto')),
                const SizedBox(width: 8),
                OutlinedButton.icon(onPressed: progreso.isEmpty ? grabarVideo : null, icon: const Icon(Icons.videocam), label: const Text('Vídeo')),
              ]),
            ),
          ]),
        ),
      );
}
