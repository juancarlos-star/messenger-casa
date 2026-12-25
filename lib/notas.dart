// Notas personales con foto, video y audio. Copia en el NAS.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:http/http.dart' as http;
import 'main.dart';

Future<Directory> _carpeta() async => Directory('${(await getApplicationDocumentsDirectory()).path}/notas').create(recursive: true);

class Notas extends StatefulWidget {
  const Notas({super.key});
  @override
  State<Notas> createState() => _Notas();
}

class _Notas extends State<Notas> {
  List<Map<String, dynamic>> notas = [];
  Directory? dir;
  bool fallo = false, ocupado = false, otra = false;
  String estado = '';

  Future<void> sincronizar() async {
    if (ocupado) {
      otra = true;
      return;
    }
    ocupado = true;
    try {
      do {
        otra = false;
        if (mounted) setState(() => estado = 'Guardando en el NAS…');
        for (final n in notas.where((n) => n['pendiente'] == true).toList()) {
          final v = n['v'];
          final r = await api('PUT', 'notas/${n['id']}', {'texto': n['texto'], 'fecha': n['fecha'], 'adjuntos': n['adjuntos']});
          for (final a in r['faltan']) {
            final ruta = '${dir!.path}/$a';
            if (File(ruta).existsSync()) await subirArchivo('POST', 'notas/${n['id']}/archivo/$a', ruta, '$a');
          }
          if (n['v'] == v) n['pendiente'] = false;
          guardar();
        }
        final nas = (await api('GET', 'notas') as List).cast<Map<String, dynamic>>();
        final ids = nas.map((n) => n['id']).toSet();
        notas.removeWhere((n) => n['pendiente'] != true && !ids.contains(n['id']));
        for (final r in nas) {
          final i = notas.indexWhere((n) => n['id'] == r['id']);
          if (i < 0) {
            notas.add(r);
          } else if (notas[i]['pendiente'] != true) {
            notas[i].addAll(r);
          }
        }
        notas.sort((a, b) => '${b['fecha']}'.compareTo('${a['fecha']}'));
        guardar();
      } while (otra);
      estado = 'Guardado en el NAS';
    } catch (e) {
      estado = 'Sin copia en el NAS: $e';
    }
    ocupado = false;
    if (mounted) setState(() {});
  }

  bool ajena(Map n) => n['de'] != null && n['de'] != yo;

  Future<void> compartir(Map<String, dynamic> n) async {
    await sincronizar();
    if (!mounted) return;
    var quien = '';
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Compartir nota'),
        content: TextField(onChanged: (v) => quien = v, decoration: InputDecoration(hintText: 'Usuario', helperText: 'Compartida con: ${(n['con'] ?? []).join(', ')}')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Quitar')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Compartir')),
        ],
      ),
    );
    if (si == null || quien.trim().isEmpty) return;
    try {
      await api('PUT', 'notas/${n['id']}/compartir', {'usuario': quien, 'si': si});
      await sincronizar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  void initState() {
    super.initState();
    leer();
  }

  Future<void> leer() async {
    try {
      final d = await _carpeta();
      final f = File('${d.path}/notas_$yo.json');
      final vieja = File('${d.path}/notas.json');
      if (!await f.exists() && await vieja.exists()) await vieja.rename(f.path);
      final l = await f.exists() ? (jsonDecode(await f.readAsString()) as List).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          dir = d;
          for (final n in l) {
            if (n['id'] == null) {
              n['id'] = '${DateTime.parse(n['fecha']).microsecondsSinceEpoch}';
              n['pendiente'] = true;
            }
          }
          notas = l;
        });
        guardar();
        sincronizar();
      }
    } catch (_) {
      if (mounted) setState(() => fallo = true); // no se escribe nada encima
    }
  }

  // Primero a un archivo aparte, para no perder las notas si la app se cierra a medias
  void guardar() {
    final t = File('${dir!.path}/notas.tmp')..writeAsStringSync(jsonEncode(notas), flush: true);
    t.renameSync('${dir!.path}/notas_$yo.json');
  }

  Future<void> abrir([Map<String, dynamic>? n]) async {
    final nota = n ?? <String, dynamic>{'id': '${DateTime.now().microsecondsSinceEpoch}', 'texto': '', 'fecha': DateTime.now().toIso8601String(), 'adjuntos': []};
    if (n == null) notas.insert(0, nota);
    final antes = jsonEncode([nota['texto'], nota['adjuntos']]);
    await Navigator.push(context, MaterialPageRoute(builder: (_) => _Editor(nota, dir!, guardar, ajena(nota))));
    if ((nota['texto'] as String).trim().isEmpty && (nota['adjuntos'] as List).isEmpty) {
      notas.remove(nota);
      if (n != null) api('DELETE', 'notas/${nota['id']}').catchError((_) {});
    } else if (!ajena(nota) && antes != jsonEncode([nota['texto'], nota['adjuntos']])) {
      nota['pendiente'] = true;
      nota['v'] = (nota['v'] ?? 0) + 1;
    }
    guardar();
    sincronizar();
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
    try {
      await api('DELETE', 'notas/${n['id']}');
    } catch (e) {
      if (mounted) aviso(context, 'Sin conexión con el NAS: no se ha borrado.');
      return;
    }
    for (final a in n['adjuntos'] as List) {
      final f = File('${dir!.path}/${a['archivo']}');
      if (f.existsSync()) f.deleteSync();
    }
    setState(() => notas.remove(n));
    guardar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mis notas'), actions: [IconButton(icon: const Icon(Icons.sync), onPressed: dir == null ? null : sincronizar)]),
        bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Text(estado, maxLines: 2))),
        floatingActionButton: dir == null ? null : FloatingActionButton(onPressed: abrir, child: const Icon(Icons.add)),
        body: fallo
            ? const Center(child: Text('No se pudieron leer las notas'))
            : notas.isEmpty
                ? const Center(child: Text('Todavía no hay notas'))
                : ListView(children: [
                    for (final n in notas)
                      ListTile(
                        title: Text((n['texto'] as String).trim().isEmpty ? '(sin texto)' : n['texto'], maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${'${n['fecha']}'.substring(0, 10)} · ${(n['adjuntos'] as List).length} adjuntos${ajena(n) ? ' · de ${n['de']}' : ''}'),
                        onLongPress: ajena(n) ? null : () => compartir(n),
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
  final bool soloVer;
  const _Editor(this.nota, this.dir, this.guardar, this.soloVer);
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

  // Si el archivo no está en este móvil (recuperado o compartido), se baja del NAS
  Future<void> ver(String a) async {
    final f = File('${widget.dir.path}/$a');
    try {
      if (!f.existsSync()) {
        aviso(context, 'Descargando…');
        final r = await http.Client().send(http.Request('GET', Uri.parse('https://$host/api/notas/${widget.nota['id']}/archivo/$a'))..headers['Authorization'] = 'Bearer $token');
        if (r.statusCode != 200) throw 'No está en el NAS';
        final t = File('${f.path}.tmp');
        await r.stream.pipe(t.openWrite());
        await t.rename(f.path);
        if (mounted) setState(() {});
      }
      await sinSonido(() => OpenFilex.open(f.path));
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Widget boton(IconData i, String t, VoidCallback f) => TextButton.icon(onPressed: grabando == null ? f : null, icon: Icon(i), label: Text(t));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nota')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              controller: texto,
              readOnly: widget.soloVer,
              maxLines: null,
              minLines: 5,
              decoration: const InputDecoration(hintText: 'Escribe aquí…', border: OutlineInputBorder()),
              onChanged: (v) {
                widget.nota['texto'] = v;
                widget.guardar();
              },
            ),
            if (!widget.soloVer) Wrap(children: [
              boton(Icons.photo_camera, 'Foto', () => media(false, ImageSource.camera)),
              boton(Icons.image, 'Imagen', () => media(false, ImageSource.gallery)),
              boton(Icons.videocam, 'Grabar video', () => media(true, ImageSource.camera)),
              boton(Icons.video_library, 'Video', () => media(true, ImageSource.gallery)),
              TextButton.icon(onPressed: audio, icon: Icon(grabando == null ? Icons.mic : Icons.stop, color: grabando == null ? null : Colors.red), label: Text(grabando == null ? 'Grabar audio' : 'Detener audio')),
            ]),
            for (final a in adjuntos)
              ListTile(
                leading: a['tipo'] == 'foto' && File('${widget.dir.path}/${a['archivo']}').existsSync()
                    ? Image.file(File('${widget.dir.path}/${a['archivo']}'), width: 56, height: 56, fit: BoxFit.cover, cacheWidth: 168)
                    : Icon(a['tipo'] == 'video' ? Icons.movie : Icons.audiotrack, size: 40),
                title: Text(a['tipo'] == 'foto' ? 'Imagen' : a['tipo'] == 'video' ? 'Video' : 'Audio'),
                onTap: () => ver('${a['archivo']}'),
                trailing: widget.soloVer ? null : IconButton(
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
