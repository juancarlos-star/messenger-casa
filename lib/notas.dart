// Notas personales con foto, video y audio. Copia en el NAS.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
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
    try {
      final amigos = await misAmigos();
      if (!mounted) return;
      final con = <String>{for (final u in (n['con'] ?? []) as List) '$u'};
      await showDialog<void>(
        context: context,
        builder: (c) => StatefulBuilder(
          builder: (c, refrescar) => SimpleDialog(title: const Text('Compartir nota con'), children: [
            if (amigos.isEmpty) const ListTile(title: Text('Todavía no tienes amigos a quienes compartir.')),
            for (final x in amigos)
              CheckboxListTile(
                title: Text('${x['display_name']}'),
                value: con.contains(x['username']),
                onChanged: (v) async {
                  try {
                    await api('PUT', 'notas/${n['id']}/compartir', {'usuario': x['username'], 'si': v == true});
                    refrescar(() => v == true ? con.add('${x['username']}') : con.remove('${x['username']}'));
                  } catch (e) {
                    if (mounted) aviso(context, e);
                  }
                },
              ),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Listo')),
          ]),
        ),
      );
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
                        title: Text(_resumen(n), maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${'${n['fecha']}'.substring(0, 10)} · ${(n['adjuntos'] as List).length} adjuntos${ajena(n) ? ' · de ${nombreDe(n['de'])}' : ''}'),
                        onLongPress: ajena(n) ? null : () => compartir(n),
                        onTap: () => abrir(n),
                        trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => borrar(n)),
                      ),
                  ]),
      );
}

// La nota se guarda en 'texto' como {titulo, pasos:[{t, m:[archivos]}]}
Map<String, dynamic> _leerPasos(Map n) {
  final s = '${n['texto']}';
  if (s.startsWith('{"titulo":')) {
    try {
      return jsonDecode(s) as Map<String, dynamic>;
    } catch (_) {}
  }
  // Nota antigua: todo en el primer paso
  return {'titulo': '', 'pasos': [{'t': s, 'm': [for (final a in n['adjuntos'] as List) a['archivo']]}]};
}

String _resumen(Map n) {
  final d = _leerPasos(n);
  final t = '${d['titulo']}'.trim();
  final r = t.isNotEmpty ? t : '${(d['pasos'] as List).isEmpty ? '' : d['pasos'][0]['t']}'.trim();
  return r.isEmpty ? '(sin texto)' : r;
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
  late final datos = _leerPasos(widget.nota);
  AudioRecorder? grab;
  String? grabando;
  Map? pasoGrabando;
  final bajando = <String>{};

  List get pasos => datos['pasos'] as List;
  List get adjuntos => widget.nota['adjuntos'] as List;
  File archivo(String a) => File('${widget.dir.path}/$a');

  @override
  void initState() {
    super.initState();
    if (pasos.isEmpty) pasos.add({'t': '', 'm': []});
    // Fotos y audios que falten (nota recuperada o compartida) se bajan solos
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (final a in List.of(adjuntos)) {
        if (mounted && a['tipo'] != 'video') await bajar('${a['archivo']}');
      }
    });
  }

  void escribir() {
    final vacia = '${datos['titulo']}'.trim().isEmpty && adjuntos.isEmpty && pasos.every((p) => '${p['t']}'.trim().isEmpty);
    widget.nota['texto'] = vacia ? '' : jsonEncode(datos);
    widget.nota['pendiente'] = true;
    widget.nota['v'] = (widget.nota['v'] ?? 0) + 1;
    widget.guardar();
  }

  void anadir(Map paso, String tipo, String a) {
    adjuntos.add({'tipo': tipo, 'archivo': a});
    (paso['m'] as List).add(a);
    escribir();
    if (mounted) setState(() {});
  }

  void quitar(Map paso, String a) {
    (paso['m'] as List).remove(a);
    adjuntos.removeWhere((x) => x['archivo'] == a);
    if (archivo(a).existsSync()) archivo(a).deleteSync();
    escribir();
    if (mounted) setState(() {});
  }

  Future<void> bajar(String a) async {
    final f = archivo(a);
    if (f.existsSync() || !bajando.add(a)) return;
    try {
      final r = await http.Client().send(http.Request('GET', Uri.parse('https://$host/api/notas/${widget.nota['id']}/archivo/$a'))..headers['Authorization'] = 'Bearer $token');
      if (r.statusCode != 200) throw 'No está en el NAS';
      final t = File('${f.path}.tmp');
      await r.stream.pipe(t.openWrite());
      await t.rename(f.path);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    bajando.remove(a);
    if (mounted) setState(() {});
  }

  Future<void> media(Map paso, bool video, ImageSource origen) async {
    try {
      final p = ImagePicker();
      final x = await sinSonido(() => video ? p.pickVideo(source: origen) : p.pickImage(source: origen, imageQuality: 88));
      if (x == null) return;
      final n = '${DateTime.now().millisecondsSinceEpoch}.${video ? 'mp4' : 'jpg'}';
      await File(x.path).copy('${widget.dir.path}/$n');
      anadir(paso, video ? 'video' : 'foto', n);
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo añadir');
    }
  }

  Future<void> audio(Map paso) async {
    if (grabando != null) {
      final n = grabando!, p = pasoGrabando!;
      setState(() => grabando = null);
      await grab!.stop();
      anadir(p, 'audio', n);
      return;
    }
    grab ??= AudioRecorder();
    if (!await grab!.hasPermission()) return;
    final n = '${DateTime.now().millisecondsSinceEpoch}.m4a';
    await grab!.start(const RecordConfig(), path: '${widget.dir.path}/$n');
    if (mounted) {
      setState(() {
        grabando = n;
        pasoGrabando = paso;
      });
    }
  }

  Future<void> elegir(Map paso) async {
    final v = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, t) in ['Hacer foto', 'Elegir imagen', 'Grabar video', 'Elegir video', 'Grabar nota de voz'].indexed)
            ListTile(leading: Icon([Icons.photo_camera, Icons.image, Icons.videocam, Icons.video_library, Icons.mic][i]), title: Text(t), onTap: () => Navigator.pop(c, i)),
        ]),
      ),
    );
    if (v == null) return;
    if (v == 4) {
      await audio(paso);
    } else {
      await media(paso, v > 1, v.isEven ? ImageSource.camera : ImageSource.gallery);
    }
  }

  @override
  void dispose() {
    // Si se sale grabando, el audio se conserva
    final n = grabando, g = grab;
    if (n != null) {
      adjuntos.add({'tipo': 'audio', 'archivo': n});
      (pasoGrabando!['m'] as List).add(n);
      g!.stop().then((_) => g.dispose());
      escribir();
    } else {
      g?.dispose();
    }
    super.dispose();
  }

  Widget mini(Map paso, String a) {
    final hay = archivo(a).existsSync();
    final Widget w = !hay
        ? Icon(a.endsWith('.mp4') ? Icons.movie : Icons.cloud_download, size: 36)
        : a.endsWith('.jpg')
            ? Image.file(archivo(a), fit: BoxFit.cover, cacheWidth: 300)
            : a.endsWith('.mp4')
                ? _Video(archivo(a))
                : _Audio(archivo(a));
    return SizedBox(
      key: ValueKey('$a$hay'),
      width: 100,
      height: 80,
      child: Stack(fit: StackFit.expand, children: [
        GestureDetector(
          onTap: () => hay ? sinSonido(() => OpenFilex.open(archivo(a).path)) : bajar(a),
          child: ClipRRect(borderRadius: BorderRadius.circular(8), child: ColoredBox(color: const Color(0x221565C0), child: w)),
        ),
        if (!widget.soloVer) Positioned(top: 0, right: 0, child: GestureDetector(onTap: () => quitar(paso, a), child: const Icon(Icons.cancel, color: Colors.red))),
      ]),
    );
  }

  Widget paso(int i, Map p, double ancho) => Card(
        key: ObjectKey(p),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Paso ${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold))),
              if (!widget.soloVer && pasos.length > 1 && grabando == null)
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    for (final a in List.of(p['m'] as List)) {
                      quitar(p, '$a');
                    }
                    setState(() => pasos.remove(p));
                    escribir();
                  },
                ),
            ]),
            Wrap(spacing: 8, runSpacing: 8, children: [
              SizedBox(
                width: (p['m'] as List).isEmpty ? ancho : ancho - 108,
                child: widget.soloVer
                    ? SelectableText('${p['t']}')
                    : TextFormField(
                        key: ObjectKey(p),
                        initialValue: '${p['t']}',
                        maxLines: null,
                        minLines: 3,
                        decoration: const InputDecoration(hintText: 'Describe este paso…', border: OutlineInputBorder()),
                        onChanged: (v) {
                          p['t'] = v;
                          escribir();
                        },
                      ),
              ),
              for (final a in p['m'] as List) mini(p, '$a'),
            ]),
            if (grabando != null && identical(pasoGrabando, p))
              TextButton.icon(onPressed: () => audio(p), icon: const Icon(Icons.stop, color: Colors.red), label: const Text('Detener audio'))
            else if (!widget.soloVer)
              TextButton.icon(onPressed: grabando == null ? () => elegir(p) : null, icon: const Icon(Icons.attach_file), label: const Text('Añadir a este paso')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.of(context).size.width - 48;
    return Scaffold(
      appBar: AppBar(title: const Text('Nota')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            TextFormField(
              initialValue: '${datos['titulo']}',
              readOnly: widget.soloVer,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(hintText: 'Título'),
              onChanged: (v) {
                datos['titulo'] = v;
                escribir();
              },
            ),
            for (final (i, p) in pasos.indexed) paso(i, p as Map, ancho),
            if (!widget.soloVer)
              FilledButton.icon(
                onPressed: () {
                  setState(() => pasos.add({'t': '', 'm': []}));
                  escribir();
                },
                icon: const Icon(Icons.add),
                label: const Text('Añadir paso'),
              ),
          ]),
        ),
      ),
    );
  }
}

// Vista previa de un video: primer fotograma con botón de reproducir
class _Video extends StatefulWidget {
  final File f;
  const _Video(this.f);
  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  late final c = VideoPlayerController.file(widget.f);

  @override
  void initState() {
    super.initState();
    c.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        if (c.value.isInitialized) VideoPlayer(c),
        const Icon(Icons.play_circle, size: 36, color: Colors.white),
      ]);
}

// Nota de voz que suena sin salir de la nota
class _Audio extends StatefulWidget {
  final File f;
  const _Audio(this.f);
  @override
  State<_Audio> createState() => _AudioState();
}

class _AudioState extends State<_Audio> {
  final p = AudioPlayer();
  bool sonando = false;

  @override
  void initState() {
    super.initState();
    p.onPlayerComplete.listen((_) {
      if (mounted) setState(() => sonando = false);
    });
  }

  @override
  void dispose() {
    p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        iconSize: 40,
        icon: Icon(sonando ? Icons.stop_circle : Icons.play_circle),
        onPressed: () async {
          sonando ? await p.stop() : await p.play(DeviceFileSource(widget.f.path));
          if (mounted) setState(() => sonando = !sonando);
        },
      );
}
