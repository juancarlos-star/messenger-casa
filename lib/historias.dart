// Historias de 24 horas: lista, creación y reproducción a pantalla completa
import 'barra.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'main.dart';

const _colores = [Color(0xFF0A68F5), Color(0xFF1E8A3C), Color(0xFF7B2CBF), Color(0xFFD35400), Color(0xFFC2185B), Color(0xFF1D2B38)];
Color _color(Map h) => _colores[((h['color'] ?? 0) as int).clamp(0, _colores.length - 1)];

String _hace(int ms) {
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes < 1) return 'Ahora mismo';
  if (d.inHours < 1) return 'Hace ${d.inMinutes} min';
  return 'Hace ${d.inHours} h';
}

class PantallaHistorias extends StatefulWidget {
  const PantallaHistorias({super.key});
  @override
  State<PantallaHistorias> createState() => _Historias();
}

class _Historias extends State<PantallaHistorias> {
  List<Map> historias = [];
  bool cargando = true, subiendo = false;
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (e['type'] == 'historias' || e['type'] == 'hello') cargar();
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
      final r = await api('GET', 'historias') as List;
      if (mounted) setState(() => historias = r.cast<Map>());
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => cargando = false);
  }

  // Las de cada persona, juntas y en orden
  List<List<Map>> get porPersona {
    final m = <String, List<Map>>{};
    for (final h in historias) {
      (m['${h['username']}'] ??= []).add(h);
    }
    final otras = m.entries.where((e) => e.key != yo).map((e) => e.value).toList();
    bool nueva(List<Map> l) => l.any((h) => h['vista'] != true);
    otras.sort((a, b) {
      if (nueva(a) != nueva(b)) return nueva(a) ? -1 : 1;
      return (b.last['created_at'] as int).compareTo(a.last['created_at'] as int);
    });
    return otras;
  }

  List<Map> get mias => historias.where((h) => h['username'] == yo).toList();

  Future<void> ver(List<List<Map>> grupos, int i) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VisorHistorias(grupos, i)));
    await cargar();
  }

  Future<void> crear() async {
    ListTile fila(BuildContext c, IconData i, String t, String v) => ListTile(leading: Icon(i, color: azul), title: Text(t), onTap: () => Navigator.pop(c, v));
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          fila(c, Icons.text_fields, 'Escribir texto', 'texto'),
          fila(c, Icons.photo_camera, 'Hacer una foto', 'foto'),
          fila(c, Icons.videocam, 'Grabar un vídeo', 'video'),
          fila(c, Icons.image, 'Foto de la galería', 'galeria'),
          fila(c, Icons.video_library, 'Vídeo de la galería', 'galeriaVideo'),
        ]),
      ),
    );
    if (v == null || !mounted) return;
    try {
      if (v == 'texto') return await crearTexto();
      final camara = v == 'foto' || v == 'video';
      final origen = camara ? ImageSource.camera : ImageSource.gallery;
      final esVideo = v == 'video' || v == 'galeriaVideo';
      final x = await sinSonido(() => esVideo
          ? ImagePicker().pickVideo(source: origen, maxDuration: const Duration(seconds: 60))
          : ImagePicker().pickImage(source: origen, maxWidth: 1600, maxHeight: 1600, imageQuality: 85));
      if (x == null || !mounted) return;
      final pie = await pedirPie(x.path, esVideo);
      if (pie == null || !mounted) return;
      setState(() => subiendo = true);
      await subirArchivo('POST', 'historias', x.path, x.name, {'texto': pie});
      if (mounted) aviso(context, 'Historia publicada');
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => subiendo = false);
  }

  Future<String?> pedirPie(String ruta, bool esVideo) {
    final campo = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Publicar historia'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (esVideo) const Icon(Icons.movie, size: 70, color: azul) else Image.file(File(ruta), height: 220, fit: BoxFit.contain),
            TextField(controller: campo, maxLength: 200, decoration: const InputDecoration(hintText: 'Añade un texto (opcional)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, campo.text.trim()), child: const Text('Publicar')),
        ],
      ),
    );
  }

  Future<void> crearTexto() async {
    final campo = TextEditingController();
    var color = 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, poner) => AlertDialog(
          title: const Text('Nueva historia'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                color: _colores[color],
                padding: const EdgeInsets.all(10),
                child: TextField(
                  controller: campo,
                  autofocus: true,
                  maxLength: 300,
                  minLines: 3,
                  maxLines: 5,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 20),
                  decoration: const InputDecoration(border: InputBorder.none, hintText: 'Escribe aquí…', hintStyle: TextStyle(color: Colors.white70), counterStyle: TextStyle(color: Colors.white70)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (var i = 0; i < _colores.length; i++)
                  GestureDetector(
                    onTap: () => poner(() => color = i),
                    child: CircleAvatar(radius: 15, backgroundColor: _colores[i], child: color == i ? const Icon(Icons.check, size: 18, color: Colors.white) : null),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Publicar')),
          ],
        ),
      ),
    );
    if (ok != true || campo.text.trim().isEmpty || !mounted) return;
    await api('POST', 'historias', {'texto': campo.text.trim(), 'color': color});
    if (mounted) aviso(context, 'Historia publicada');
    await cargar();
  }

  String busca = '', filtro = 'Todas';

  Future<void> opciones(String v) async {
    try {
      if (v == 'texto') await crearTexto();
      if (v == 'vistas') {
        for (final h in historias.where((h) => h['username'] != yo && h['vista'] != true)) {
          await api('POST', 'historias/${h['id']}/vista');
        }
      }
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final propias = mias;
    final otras = porPersona.where((g) => '${g.first['display_name']}'.toLowerCase().contains(busca.toLowerCase())).toList();
    bool nueva(List<Map> g) => g.any((h) => h['vista'] != true);
    final recientes = filtro == 'Vistas' ? <List<Map>>[] : otras.where(nueva).toList();
    final vistas = filtro == 'Sin ver' ? <List<Map>>[] : otras.where((g) => !nueva(g)).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFD6ECFF),
      resizeToAvoidBottomInset: false,
      body: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: LayoutBuilder(builder: (_, caja) {
          final a = caja.maxWidth / 672, b = caja.maxHeight / 1456, k = a < b ? a : b;
          Widget en(double x, double y, double w, double h, Widget hijo) =>
              Positioned(left: x * k, top: y * k, width: w * k, height: h * k, child: hijo);
          TextStyle letra(double t, [FontWeight p = FontWeight.w400, Color c = const Color(0xFF06152F)]) =>
              TextStyle(fontFamily: 'Nunito', fontSize: t * k, fontWeight: p, color: c);

          Widget seccion(String t) => SizedBox(
                height: 58 * k,
                child: Row(children: [
                  Text(t, style: letra(27, FontWeight.w800, const Color(0xFF0B5198))),
                  SizedBox(width: 18 * k),
                  Expanded(child: Container(height: 2 * k, color: const Color(0x773F8FD0))),
                ]),
              );

          // Miniatura de la última historia
          Widget mini(Map h) => ClipRRect(
                borderRadius: BorderRadius.circular(16 * k),
                child: SizedBox(
                  width: 85 * k,
                  height: 85 * k,
                  child: h['tipo'] == 'image'
                      ? Image.network('https://$host${h['url']}', headers: {'Authorization': 'Bearer $token'}, fit: BoxFit.cover, cacheWidth: 250)
                      : ColoredBox(color: _color(h), child: Icon(h['tipo'] == 'video' ? Icons.play_arrow : Icons.text_fields, color: Colors.white, size: 44 * k)),
                ),
              );

          Widget fila(String usuario, int version, String titulo, String sub, bool azulAro, VoidCallback f, {Widget? fin, bool mas = false}) => Container(
                height: 125 * k,
                margin: EdgeInsets.only(bottom: 8 * k),
                decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/imagenes/globo_chat.png'), fit: BoxFit.fill)),
                child: InkWell(
                  onTap: f,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 22 * k),
                    child: Row(children: [
                      Stack(children: [
                        Container(
                          width: 88 * k,
                          height: 88 * k,
                          padding: EdgeInsets.all(4 * k),
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: azulAro ? const Color(0xFF0A68F5) : const Color(0xFF8FA9C8), width: 4 * k)),
                          child: Avatar(usuario, version, 72 * k, '', punto: false),
                        ),
                        if (mas)
                          Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 16 * k, backgroundColor: const Color(0xFF0A68F5), child: Icon(Icons.add, size: 26 * k, color: Colors.white))),
                      ]),
                      SizedBox(width: 22 * k),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: letra(30, FontWeight.w700)),
                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: letra(23, FontWeight.w400, const Color(0xFF3D536E))),
                        ]),
                      ),
                      if (fin != null) fin,
                    ]),
                  ),
                ),
              );

          Widget persona(List<Map> g) => fila('${g.first['username']}', (g.first['avatar'] ?? 0) as int, '${g.first['display_name']}',
              _hace(g.last['created_at'] as int), nueva(g), () => ver(otras, otras.indexOf(g)), fin: mini(g.last));

          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 672 * k,
              height: 1456 * k,
              child: Stack(children: [
                Positioned.fill(child: Image.asset('assets/imagenes/fondo_hist.jpg', fit: BoxFit.fill)),
                en(515, 95, 80, 72, InkWell(onTap: subiendo ? null : crear)),
                en(605, 95, 60, 72, PopupMenuButton<String>(
                  onSelected: opciones,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'texto', child: Text('Historia de texto')),
                    PopupMenuItem(value: 'vistas', child: Text('Marcar todas como vistas')),
                    PopupMenuItem(value: 'actualizar', child: Text('Actualizar')),
                  ],
                  child: const SizedBox.expand(),
                )),
                en(96, 218, 440, 60, ColoredBox(
                  color: const Color(0xFFDCEEFF),
                  child: TextField(
                    onChanged: (v) => setState(() => busca = v),
                    style: letra(27),
                    decoration: InputDecoration(border: InputBorder.none, isDense: true,
                        contentPadding: EdgeInsets.all(12 * k), hintText: 'Buscar historias…', hintStyle: letra(27, FontWeight.w400, const Color(0xFF3D536E))),
                  ),
                )),
                en(578, 210, 78, 76, PopupMenuButton<String>(
                  tooltip: 'Filtrar',
                  initialValue: filtro,
                  onSelected: (v) => setState(() => filtro = v),
                  itemBuilder: (_) => [for (final f in ['Todas', 'Sin ver', 'Vistas']) PopupMenuItem(value: f, child: Text(f))],
                  child: const SizedBox.expand(),
                )),
                en(24, 300, 624, 940, cargando
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: cargar,
                        child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
                          if (subiendo) const LinearProgressIndicator(),
                          seccion('MI HISTORIA'),
                          fila(yo, miAvatar, 'Mi historia', propias.isEmpty ? 'Añadir a mi historia' : _hace(propias.last['created_at'] as int),
                              propias.isNotEmpty, propias.isEmpty ? crear : () => ver([propias], 0),
                              mas: propias.isEmpty, fin: propias.isEmpty ? null : mini(propias.last)),
                          if (recientes.isNotEmpty) seccion('RECIENTES'),
                          for (final g in recientes) persona(g),
                          if (vistas.isNotEmpty) seccion('VISTAS'),
                          for (final g in vistas) persona(g),
                        ]),
                      )),
                en(8, 1250, 656, 126, BarraMenu(2, (i) {
                  if (i != 2) Navigator.pop(context, i);
                })),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

class VisorHistorias extends StatefulWidget {
  final List<List<Map>> grupos;
  final int inicial;
  const VisorHistorias(this.grupos, this.inicial, {super.key});
  @override
  State<VisorHistorias> createState() => _Visor();
}

class _Visor extends State<VisorHistorias> with SingleTickerProviderStateMixin {
  late final AnimationController avance;
  late int g = widget.inicial;
  int n = 0;
  VideoPlayerController? video;
  bool listo = false, fallo = false, cerrado = false;

  List<Map> get grupo => widget.grupos[g];
  Map get h => grupo[n];
  Map<String, String> get cabeceras => {'Authorization': 'Bearer $token'};

  @override
  void initState() {
    super.initState();
    avance = AnimationController(vsync: this)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) siguiente();
      });
    final sinVer = grupo.indexWhere((x) => x['vista'] != true);
    if (sinVer > 0) n = sinVer;
    // precargar la foto necesita la pantalla ya montada
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) preparar();
    });
  }

  @override
  void dispose() {
    avance.dispose();
    video?.dispose();
    super.dispose();
  }

  Future<void> preparar() async {
    final actual = h;
    avance.stop();
    avance.value = 0;
    video?.dispose();
    video = null;
    setState(() => listo = fallo = false);
    try {
      var dura = const Duration(seconds: 6);
      if (actual['tipo'] == 'video') {
        final v = VideoPlayerController.networkUrl(Uri.parse('https://$host${actual['url']}'), httpHeaders: cabeceras);
        video = v;
        await v.initialize().timeout(const Duration(seconds: 40));
        if (!mounted || video != v) return;
        dura = v.value.duration;
        v.play();
      } else if (actual['tipo'] == 'image') {
        Object? error;
        await precacheImage(NetworkImage('https://$host${actual['url']}', headers: cabeceras), context, onError: (e, _) => error = e);
        if (error != null) throw error!;
      }
      if (!mounted || !identical(actual, h)) return;
      setState(() => listo = true);
      avance.duration = dura.inMilliseconds > 0 ? dura : const Duration(seconds: 6);
      avance.forward();
      actual['vista'] = true;
      if (actual['username'] != yo) api('POST', 'historias/${actual['id']}/vista').catchError((_) => null);
    } catch (_) {
      if (mounted && identical(actual, h)) setState(() => fallo = true);
    }
  }

  void salir() {
    if (cerrado) return;
    cerrado = true;
    Navigator.pop(context);
  }

  void siguiente() {
    if (n < grupo.length - 1) {
      n++;
    } else if (g < widget.grupos.length - 1) {
      g++;
      n = 0;
    } else {
      return salir();
    }
    preparar();
  }

  void anterior() {
    if (n > 0) {
      n--;
    } else if (g > 0) {
      g--;
      n = 0;
    }
    preparar();
  }

  void pausar() {
    avance.stop();
    video?.pause();
  }

  void seguir() {
    if (!listo || !mounted) return;
    avance.forward();
    video?.play();
  }

  Future<void> borrar() async {
    pausar();
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: const Text('¿Borrar esta historia?'), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
      ]),
    );
    if (!mounted) return;
    if (si != true) return seguir();
    try {
      await api('DELETE', 'historias/${h['id']}');
      if (mounted) salir();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> verVistas() async {
    pausar();
    final l = (h['vistas'] as List?) ?? [];
    await showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: l.isEmpty
            ? const Padding(padding: EdgeInsets.all(24), child: Text('Todavía no la ha visto nadie.'))
            : ListView(shrinkWrap: true, children: [for (final x in l) ListTile(leading: const Icon(Icons.visibility), title: Text('$x'))]),
      ),
    );
    seguir();
  }

  Widget contenido() {
    if (fallo) return const Center(child: Text('No se pudo cargar la historia.', style: TextStyle(color: Colors.white)));
    if (!listo) return const Center(child: CircularProgressIndicator(color: Colors.white));
    if (h['tipo'] == 'texto') {
      return Container(
        color: _color(h),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(28),
        child: Text('${h['texto']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
      );
    }
    if (h['tipo'] == 'video') return Center(child: AspectRatio(aspectRatio: video!.value.aspectRatio, child: VideoPlayer(video!)));
    return Center(child: Image.network('https://$host${h['url']}', headers: cabeceras, fit: BoxFit.contain, width: double.infinity, height: double.infinity));
  }

  @override
  Widget build(BuildContext context) {
    final propia = h['username'] == yo;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          // Toca a la izquierda para volver y a la derecha para avanzar; mantén pulsado para pausar
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (e) => e.localPosition.dx < MediaQuery.of(context).size.width / 3 ? anterior() : siguiente(),
              onLongPressStart: (_) => pausar(),
              onLongPressEnd: (_) => seguir(),
              child: contenido(),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Column(children: [
              Row(children: [
                for (var i = 0; i < grupo.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedBuilder(
                        animation: avance,
                        builder: (_, __) => LinearProgressIndicator(
                            value: i < n ? 1 : (i == n ? avance.value : 0), minHeight: 3, color: Colors.white, backgroundColor: Colors.white30),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Avatar('${h['username']}', (h['avatar'] ?? 0) as int, 38, '', punto: false),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${propia ? 'Mi historia' : h['display_name']}\n${_hace(h['created_at'] as int)}',
                      style: const TextStyle(color: Colors.white, fontSize: 13, shadows: [Shadow(blurRadius: 4)])),
                ),
                if (propia) IconButton(icon: const Icon(Icons.delete_outline, color: Colors.white), onPressed: borrar),
                IconButton(
                  tooltip: 'Salir',
                  style: IconButton.styleFrom(backgroundColor: Colors.black45),
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                  onPressed: salir,
                ),
              ]),
            ]),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (h['tipo'] != 'texto' && '${h['texto']}'.isNotEmpty)
                IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                    child: Text('${h['texto']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
              if (propia)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.black45),
                  onPressed: verVistas,
                  icon: const Icon(Icons.visibility),
                  label: Text('${((h['vistas'] as List?) ?? []).length}'),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
