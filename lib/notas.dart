// Notas personales con foto, video y audio. Se guardan solo en este teléfono.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'main.dart' show sinSonido;

Future<Directory> _carpeta() async => Directory('${(await getApplicationDocumentsDirectory()).path}/notas').create(recursive: true);

class Notas extends StatefulWidget {
  const Notas({super.key});
  @override
  State<Notas> createState() => _Notas();
}

class _Notas extends State<Notas> {
  List<Map<String, dynamic>> notas = [];
  Directory? dir;
  bool fallo = false;

  @override
  void initState() {
    super.initState();
    leer();
  }

  Future<void> leer() async {
    try {
      final d = await _carpeta();
      final f = File('${d.path}/notas.json');
      final l = await f.exists() ? (jsonDecode(await f.readAsString()) as List).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          dir = d;
          notas = l;
        });
      }
    } catch (_) {
      if (mounted) setState(() => fallo = true); // no se escribe nada encima
    }
  }

  // Primero a un archivo aparte, para no perder las notas si la app se cierra a medias
  void guardar() {
    final t = File('${dir!.path}/notas.tmp')..writeAsStringSync(jsonEncode(notas), flush: true);
    t.renameSync('${dir!.path}/notas.json');
  }

  Future<void> abrir([Map<String, dynamic>? n]) async {
    final nota = n ?? {'texto': '', 'fecha': DateTime.now().toIso8601String(), 'adjuntos': []};
    if (n == null) notas.insert(0, nota);
    await Navigator.push(context, MaterialPageRoute(builder: (_) => _Editor(nota, dir!, guardar)));
    if ((nota['texto'] as String).trim().isEmpty && (nota['adjuntos'] as List).isEmpty) notas.remove(nota);
    guardar();
    if (mounted) setState(() {});
  }

  Future<void> borrar(Map<String, dynamic> n) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: const Text('¿Borrar esta nota?'), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
      ]),
    );
    if (si != true || !mounted) return;
    for (final a in n['adjuntos'] as List) {
      final f = File('${dir!.path}/${a['archivo']}');
      if (f.existsSync()) f.deleteSync();
    }
    setState(() => notas.remove(n));
    guardar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mis notas')),
        floatingActionButton: dir == null ? null : FloatingActionButton(onPressed: abrir, child: const Icon(Icons.add)),
        body: fallo
            ? const Center(child: Text('No se pudieron leer las notas'))
            : notas.isEmpty
                ? const Center(child: Text('Todavía no hay notas'))
                : ListView(children: [
                    for (final n in notas)
                      ListTile(
                        title: Text((n['texto'] as String).trim().isEmpty ? '(sin texto)' : n['texto'], maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${'${n['fecha']}'.substring(0, 10)} · ${(n['adjuntos'] as List).length} adjuntos'),
                        onTap: () => abrir(n),
                        trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => borrar(n)),
                      ),
                  ]),
      );
}

class _Editor extends StatefulWidget {
  final Map<String, dynamic> nota;
  final Directory dir;
  final VoidCallback guardar;
  const _Editor(this.nota, this.dir, this.guardar);
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final texto = TextEditingController(text: widget.nota['texto']);
  AudioRecorder? grab;
  String? grabando;

  List get adjuntos => widget.nota['adjuntos'] as List;

  void anadir(String tipo, String archivo) {
    adjuntos.add({'tipo': tipo, 'archivo': archivo});
    widget.guardar();
    if (mounted) setState(() {});
  }

  Future<void> media(bool video, ImageSource origen) async {
    try {
      final p = ImagePicker();
      final x = await sinSonido(() => video ? p.pickVideo(source: origen) : p.pickImage(source: origen, imageQuality: 88));
      if (x == null) return;
      final n = '${DateTime.now().millisecondsSinceEpoch}.${video ? 'mp4' : 'jpg'}';
      await File(x.path).copy('${widget.dir.path}/$n');
      anadir(video ? 'video' : 'foto', n);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo añadir')));
    }
  }

  Future<void> audio() async {
    if (grabando != null) {
      final n = grabando!;
      setState(() => grabando = null);
      await grab!.stop();
      anadir('audio', n);
      return;
    }
    grab ??= AudioRecorder();
    if (!await grab!.hasPermission()) return;
    final n = '${DateTime.now().millisecondsSinceEpoch}.m4a';
    await grab!.start(const RecordConfig(), path: '${widget.dir.path}/$n');
    if (mounted) setState(() => grabando = n);
  }

  @override
  void dispose() {
    // Si se sale grabando, el audio se conserva
    final n = grabando, g = grab;
    if (n != null) {
      adjuntos.add({'tipo': 'audio', 'archivo': n});
      g!.stop().then((_) => g.dispose());
      widget.guardar();
    } else {
      g?.dispose();
    }
    texto.dispose();
    super.dispose();
  }

  Widget boton(IconData i, String t, VoidCallback f) => TextButton.icon(onPressed: grabando == null ? f : null, icon: Icon(i), label: Text(t));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nota')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              controller: texto,
              maxLines: null,
              minLines: 5,
              decoration: const InputDecoration(hintText: 'Escribe aquí…', border: OutlineInputBorder()),
              onChanged: (v) {
                widget.nota['texto'] = v;
                widget.guardar();
              },
            ),
            Wrap(children: [
              boton(Icons.photo_camera, 'Foto', () => media(false, ImageSource.camera)),
              boton(Icons.image, 'Imagen', () => media(false, ImageSource.gallery)),
              boton(Icons.videocam, 'Grabar video', () => media(true, ImageSource.camera)),
              boton(Icons.video_library, 'Video', () => media(true, ImageSource.gallery)),
              TextButton.icon(onPressed: audio, icon: Icon(grabando == null ? Icons.mic : Icons.stop, color: grabando == null ? null : Colors.red), label: Text(grabando == null ? 'Grabar audio' : 'Detener audio')),
            ]),
            for (final a in adjuntos)
              ListTile(
                leading: a['tipo'] == 'foto'
                    ? Image.file(File('${widget.dir.path}/${a['archivo']}'), width: 56, height: 56, fit: BoxFit.cover, cacheWidth: 168)
                    : Icon(a['tipo'] == 'video' ? Icons.movie : Icons.audiotrack, size: 40),
                title: Text(a['tipo'] == 'foto' ? 'Imagen' : a['tipo'] == 'video' ? 'Video' : 'Audio'),
                onTap: () => sinSonido(() => OpenFilex.open('${widget.dir.path}/${a['archivo']}')),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    final f = File('${widget.dir.path}/${a['archivo']}');
                    setState(() => adjuntos.remove(a));
                    widget.guardar();
                    if (f.existsSync()) f.deleteSync();
                  },
                ),
              ),
          ]),
        ),
      );
}
