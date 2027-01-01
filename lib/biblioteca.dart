import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'grabar.dart';
import 'main.dart';

// ---------- Biblioteca de grabaciones: videollamadas, llamadas y notas de audio ----------

Future<void> abrirBiblioteca(BuildContext c) async {
  subirPendientes();
  await Navigator.push(c, MaterialPageRoute(builder: (_) => const Biblioteca()));
}

const _azul = Color(0xFF17507F);
const _linea = Color(0xFFB4C8D6);

class _Item {
  final String id, tipo, nombreArchivo; // tipo: video, voz o nota
  final DateTime fecha;
  final String con;
  final List<String> participantes;
  final String? url, ruta; // en el servidor o en el móvil
  final Map? msg; // nota de voz de un chat
  int? bytes;
  _Item({required this.id, required this.tipo, required this.nombreArchivo, required this.fecha, this.con = '', this.participantes = const [], this.url, this.ruta, this.msg, this.bytes});
}

String _dos(int n) => n.toString().padLeft(2, '0');
String _dia(DateTime d) => '${_dos(d.day)}/${_dos(d.month)}/${d.year}';
String _hora(DateTime d) => '${_dos(d.hour)}:${_dos(d.minute)}';
String _peso(int? b) {
  if (b == null) return '… MB';
  if (b < 104858) return '${(b / 1024).ceil()} KB';
  return '${(b / 1048576).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

String _duracion(int? ms) {
  if (ms == null) return '--:--';
  final s = (ms / 1000).round();
  return s >= 3600 ? '${s ~/ 3600}:${_dos(s % 3600 ~/ 60)}:${_dos(s % 60)}' : '${_dos(s ~/ 60)}:${_dos(s % 60)}';
}

class Biblioteca extends StatefulWidget {
  const Biblioteca({super.key});
  @override
  State<Biblioteca> createState() => _Biblioteca();
}

class _Biblioteca extends State<Biblioteca> {
  final items = <_Item>[];
  final favoritos = <String>{}, ocultas = <String>{}, marcadas = <String>{};
  Map<String, dynamic> nombres = {}, notas = {}, pesos = {}, duraciones = {}, meta = {};
  int pestana = 0, orden = 0, pendientes = 0; // pestañas: todas, video, voz, notas, favoritos
  bool enLista = false, cargando = true, seleccionando = false;
  String filtro = '', fallo = '';
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> _leerAjustes() async {
    final p = prefs = await SharedPreferences.getInstance();
    try {
      final m = jsonDecode(p.getString('biblio_$yo') ?? '{}') as Map<String, dynamic>;
      favoritos.addAll([for (final x in (m['favs'] ?? []) as List) '$x']);
      ocultas.addAll([for (final x in (m['ocultas'] ?? []) as List) '$x']);
      nombres = {...?(m['nombres'] as Map?)?.cast<String, dynamic>()};
      notas = {...?(m['notas'] as Map?)?.cast<String, dynamic>()};
      pesos = {...?(m['pesos'] as Map?)?.cast<String, dynamic>()};
      duraciones = {...?(m['dur'] as Map?)?.cast<String, dynamic>()};
      enLista = m['lista'] == true;
      orden = (m['orden'] ?? 0) as int;
      meta = jsonDecode(p.getString('grabmeta') ?? '{}') as Map<String, dynamic>;
    } catch (_) {}
  }

  void _guardarAjustes() => prefs?.setString(
      'biblio_$yo',
      jsonEncode({
        'favs': favoritos.toList(),
        'ocultas': ocultas.toList(),
        'nombres': nombres,
        'notas': notas,
        'pesos': pesos,
        'dur': duraciones,
        'lista': enLista,
        'orden': orden,
      }));

  Future<void> cargar() async {
    if (prefs == null) await _leerAjustes();
    if (!mounted) return;
    setState(() {
      cargando = true;
      fallo = '';
    });
    final nuevos = <_Item>[];
    // 1. Llamadas y videollamadas guardadas en el NAS
    try {
      for (final x in await api('GET', 'grabaciones') as List) {
        final n = '$x';
        if (n.length < 15) continue;
        final sello = n.substring(0, 15);
        final m = meta[sello] as Map?;
        nuevos.add(_Item(
          id: n,
          tipo: n.contains('-video') ? 'video' : 'voz',
          nombreArchivo: n,
          fecha: DateTime.tryParse('${sello.substring(0, 8)}T${sello.substring(9)}') ?? DateTime(2000),
          con: '${m?['con'] ?? ''}',
          participantes: [for (final p in (m?['p'] ?? []) as List) '$p'],
          url: '/api/grabaciones/ver/$n',
        ));
      }
    } catch (e) {
      fallo = 'No se pudo conectar con el NAS: $e';
    }
    // 2. Notas grabadas desde la biblioteca (en el móvil)
    try {
      for (final f in (await carpetaApp('notas')).listSync().whereType<File>()) {
        final n = f.path.split('/').last;
        nuevos.add(_Item(
          id: 'nota:$n',
          tipo: 'nota',
          nombreArchivo: n,
          fecha: f.lastModifiedSync(),
          ruta: f.path,
          bytes: f.lengthSync(),
        ));
      }
      pendientes = (await carpetaApp('pendientes')).listSync().length;
    } catch (_) {}
    if (!mounted) return;
    setState(() => items
      ..clear()
      ..addAll(nuevos));
    await _notasDeChats();
    if (!mounted) return;
    setState(() => cargando = false);
    await _completar();
  }

  // 3. Notas de voz de los chats
  Future<void> _notasDeChats() async {
    try {
      final chats = [...await api('GET', 'contacts') as List];
      try {
        chats.addAll(await api('GET', 'groups') as List);
      } catch (_) {}
      for (final c in chats) {
        if (!mounted) return;
        try {
          final r = await api('GET', 'messages/${c['username']}?limit=200') as List;
          for (final m in r) {
            final f = m['file'];
            if (f == null || m['deleted'] == true) continue;
            if (m['type'] != 'audio' && !'${f['name']}'.startsWith('nota_de_voz')) continue;
            final quien = m['from'] == yo ? miNombre : '${m['from_name'] ?? c['display_name']}';
            items.add(_Item(
              id: 'msg:${m['id']}',
              tipo: 'nota',
              nombreArchivo: '${f['name']}',
              fecha: DateTime.fromMillisecondsSinceEpoch(m['created_at']),
              con: quien,
              participantes: ['${c['display_name']}'],
              url: '${f['url']}',
              msg: m as Map,
              bytes: (f['size'] as num?)?.toInt(),
            ));
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  // Peso y duración de lo que todavía no se conoce (se guardan para la próxima vez)
  Future<void> _completar() async {
    for (final it in List.of(items)) {
      if (!mounted) return;
      if (it.bytes == null) {
        it.bytes = (pesos[it.id] as num?)?.toInt();
        if (it.bytes == null) {
          final b = await _pesoRemoto(it.url!);
          if (b != null) {
            it.bytes = b;
            pesos[it.id] = b;
          }
        }
        if (mounted) setState(() {});
      }
    }
    for (final it in List.of(items)) {
      if (!mounted) return;
      if (duraciones[it.id] != null) continue;
      final c = it.ruta != null
          ? VideoPlayerController.file(File(it.ruta!))
          : VideoPlayerController.networkUrl(Uri.parse('https://$host${it.url}'), httpHeaders: {'Authorization': 'Bearer $token'});
      try {
        await c.initialize().timeout(const Duration(seconds: 20));
        duraciones[it.id] = c.value.duration.inMilliseconds;
        if (mounted) setState(() {});
      } catch (_) {
      } finally {
        await c.dispose();
      }
    }
    _guardarAjustes();
  }

  // Pide solo el primer byte: la respuesta dice cuánto pesa el archivo completo
  Future<int?> _pesoRemoto(String url) async {
    final cli = http.Client();
    try {
      final req = http.Request('GET', Uri.parse('https://$host$url'));
      req.headers['Authorization'] = 'Bearer $token';
      req.headers['Range'] = 'bytes=0-0';
      final res = await cli.send(req).timeout(const Duration(seconds: 15));
      final rango = res.headers['content-range'];
      if (rango != null && rango.contains('/')) return int.tryParse(rango.split('/').last);
      return res.statusCode == 200 ? res.contentLength : null;
    } catch (_) {
      return null;
    } finally {
      cli.close();
    }
  }

  // ---------- Datos que se muestran ----------
  String titulo(_Item it) {
    final propio = nombres[it.id];
    if (propio != null) return '$propio';
    if (it.tipo == 'nota') return it.con.isEmpty ? 'Nota de audio' : 'Nota de voz - ${it.con}';
    final base = it.tipo == 'video' ? 'Videollamada' : 'Llamada de Voz';
    if (it.participantes.length > 1) return '$base Grupal';
    return it.con.isEmpty ? base : '$base con ${it.con}';
  }

  bool _enPestana(_Item it, int p) => switch (p) {
        1 => it.tipo == 'video',
        2 => it.tipo == 'voz',
        3 => it.tipo == 'nota',
        4 => favoritos.contains(it.id),
        _ => true,
      };

  List<_Item> get visibles {
    final q = filtro.toLowerCase();
    final l = items
        .where((it) => !ocultas.contains(it.id) && _enPestana(it, pestana))
        .where((it) => q.isEmpty || '${titulo(it)} ${_dia(it.fecha)} ${notas[it.id] ?? ''} ${it.participantes.join(' ')} ${it.msg?['transcript'] ?? ''}'.toLowerCase().contains(q))
        .toList();
    l.sort((a, b) => switch (orden) {
          1 => a.fecha.compareTo(b.fecha),
          2 => (b.bytes ?? 0).compareTo(a.bytes ?? 0),
          3 => titulo(a).compareTo(titulo(b)),
          _ => b.fecha.compareTo(a.fecha),
        });
    return l;
  }

  int _total(Iterable<_Item> l) => l.fold(0, (a, it) => a + (it.bytes ?? 0));

  // ---------- Acciones ----------
  void reproducir(_Item it) {
    if (it.ruta != null) {
      showDialog(context: context, builder: (_) => _Reproductor(titulo(it), it.ruta!));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VisorVideo({'url': it.url, 'name': titulo(it)})));
    }
  }

  void favorito(_Item it) {
    setState(() => favoritos.contains(it.id) ? favoritos.remove(it.id) : favoritos.add(it.id));
    _guardarAjustes();
  }

  Future<String?> _pedirTexto(String t, String inicial, {int lineas = 1}) {
    final c = TextEditingController(text: inicial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t),
        content: TextField(controller: c, maxLines: lineas),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
  }

  Future<void> _editar(_Item it, Map<String, dynamic> donde, String t, String inicial, {int lineas = 1}) async {
    final v = await _pedirTexto(t, inicial, lineas: lineas);
    if (v == null || !mounted) return;
    setState(() => v.isEmpty ? donde.remove(it.id) : donde[it.id] = v);
    _guardarAjustes();
  }

  void verNotas(_Item it) => _editar(it, notas, 'Notas de la grabación', '${notas[it.id] ?? ''}', lineas: 5);

  Future<void> transcripcion(_Item it) async {
    final t = it.msg?['transcript'];
    if (t == null) {
      try {
        await api('POST', 'msg/${it.msg!['id']}/transcribir');
        if (mounted) aviso(context, 'Pasando a texto... vuelve a tocar "Transcripción" en unos segundos.');
        final chat = items.where((x) => x.msg != null).toList();
        await Future.delayed(const Duration(seconds: 6));
        if (!mounted) return;
        items.removeWhere((x) => chat.contains(x));
        await _notasDeChats();
        if (mounted) setState(() {});
      } catch (e) {
        if (mounted) aviso(context, e);
      }
      return;
    }
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Transcripción'),
        content: SingleChildScrollView(child: SelectableText('$t')),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar'))],
      ),
    );
  }

  void participantes(_Item it) => showDialog(
        context: context,
        builder: (d) => SimpleDialog(title: const Text('Participantes'), children: [
          for (final p in [miNombre, ...it.participantes]) ListTile(leading: const Icon(Icons.person, color: _azul), title: Text(p)),
        ]),
      );

  void informacion(_Item it) {
    Widget dato(String a, String b) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text.rich(TextSpan(children: [TextSpan(text: '$a: ', style: const TextStyle(fontWeight: FontWeight.bold)), TextSpan(text: b)])),
        );
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titulo(it)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            dato('Tipo', it.tipo == 'video' ? 'Videollamada' : (it.tipo == 'voz' ? 'Llamada de voz' : 'Nota de audio')),
            dato('Archivo', it.nombreArchivo),
            dato('Fecha', _dia(it.fecha)),
            dato('Hora', _hora(it.fecha)),
            dato('Duración', _duracion((duraciones[it.id] as num?)?.toInt())),
            dato('Peso', _peso(it.bytes)),
            dato('Guardado en', it.msg != null ? 'Chat (servidor del NAS)' : (it.ruta != null ? 'Este móvil' : 'NAS, carpeta grabaciones')),
            if (it.participantes.isNotEmpty) dato(it.msg != null ? 'Conversación' : 'Con', it.participantes.join(', ')),
            if (notas[it.id] != null) dato('Notas', '${notas[it.id]}'),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar'))],
      ),
    );
  }

  String _nombreSalida(_Item it) => it.nombreArchivo.contains('.') ? it.nombreArchivo : '${it.nombreArchivo}.m4a';

  Future<String> _enElMovil(_Item it) async => it.ruta ?? await bajar({'url': it.url, 'name': _nombreSalida(it), 'size': it.bytes});

  Future<void> guardarEnMovil(_Item it) async {
    if ((it.bytes ?? 0) > 300 * 1048576) {
      aviso(context, '${titulo(it)} pesa demasiado para copiarlo. Usa "Abrir en otra app".');
      return;
    }
    try {
      aviso(context, 'Preparando ${titulo(it)}...');
      final datos = await File(await _enElMovil(it)).readAsBytes();
      final r = await sinSonido(() => FilePicker.platform.saveFile(fileName: _nombreSalida(it), bytes: datos));
      if (r != null && mounted) aviso(context, 'Guardado en el móvil.');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> abrirFuera(_Item it) async {
    try {
      aviso(context, 'Abriendo...');
      final ruta = await _enElMovil(it);
      await sinSonido(() => OpenFilex.open(ruta));
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> enviarAContacto(_Item it) async {
    try {
      final cs = await api('GET', 'contacts') as List;
      if (!mounted) return;
      final c = await showDialog<Map>(
        context: context,
        builder: (d) => SimpleDialog(title: const Text('Enviar a...'), children: [
          for (final x in cs) SimpleDialogOption(onPressed: () => Navigator.pop(d, x as Map), child: Text('${x['display_name']}')),
        ]),
      );
      if (c == null || !mounted) return;
      aviso(context, 'Enviando a ${c['display_name']}...');
      await subirArchivo('POST', 'messages/${c['username']}', await _enElMovil(it), it.tipo == 'nota' ? 'nota_de_voz.m4a' : _nombreSalida(it), {'text': ''});
      if (mounted) aviso(context, 'Enviado.');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> quitar(_Item it) async {
    final borra = it.ruta != null;
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(borra ? '¿Eliminar esta nota?' : '¿Quitar de la biblioteca?'),
        content: Text(borra ? 'Se borrará del móvil.' : 'El archivo sigue guardado en el NAS. Puedes restaurarlo desde Ajustes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(borra ? 'Eliminar' : 'Quitar')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    try {
      if (borra) {
        await File(it.ruta!).delete();
        items.remove(it);
      } else {
        ocultas.add(it.id);
      }
      _guardarAjustes();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  void opciones(_Item it) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (h) {
          Widget op(IconData i, String t, VoidCallback f) => ListTile(
              dense: true,
              leading: Icon(i, color: _azul),
              title: Text(t),
              onTap: () {
                Navigator.pop(h);
                f();
              });
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                op(Icons.play_arrow, 'Reproducir', () => reproducir(it)),
                op(Icons.info_outline, 'Información del archivo', () => informacion(it)),
                op(favoritos.contains(it.id) ? Icons.star : Icons.star_border, favoritos.contains(it.id) ? 'Quitar de favoritos' : 'Añadir a favoritos', () => favorito(it)),
                op(Icons.edit, 'Cambiar nombre', () => _editar(it, nombres, 'Nombre', titulo(it))),
                op(Icons.notes, 'Notas', () => verNotas(it)),
                if (it.msg != null) op(Icons.subtitles_outlined, 'Transcripción', () => transcripcion(it)),
                op(Icons.send, 'Enviar a un contacto', () => enviarAContacto(it)),
                op(Icons.download, 'Guardar en el móvil', () => guardarEnMovil(it)),
                op(Icons.open_in_new, 'Abrir en otra app', () => abrirFuera(it)),
                op(Icons.delete_outline, it.ruta != null ? 'Eliminar' : 'Quitar de la biblioteca', () => quitar(it)),
              ]),
            ),
          );
        },
      );

  Future<void> ajustes() async {
    final v = await showDialog<int>(
      context: context,
      builder: (d) => SimpleDialog(title: const Text('Ajustes'), children: [
        for (final (i, t) in const [(0, 'Más recientes primero'), (1, 'Más antiguas primero'), (2, 'Las que más pesan primero'), (3, 'Por nombre')])
          ListTile(leading: Icon(orden == i ? Icons.radio_button_checked : Icons.radio_button_off), title: Text(t), onTap: () => Navigator.pop(d, i)),
        const Divider(),
        ListTile(leading: const Icon(Icons.restore), title: Text('Restaurar quitadas (${ocultas.length})'), onTap: () => Navigator.pop(d, 10)),
        ListTile(leading: const Icon(Icons.refresh), title: const Text('Actualizar la lista'), onTap: () => Navigator.pop(d, 11)),
      ]),
    );
    if (v == null || !mounted) return;
    if (v == 11) {
      if (!cargando) cargar();
      return;
    }
    setState(() {
      if (v == 10) {
        ocultas.clear();
      } else {
        orden = v;
      }
    });
    _guardarAjustes();
  }

  void almacenamiento() {
    final l = items.where((it) => !ocultas.contains(it.id)).toList();
    String linea(String t, String tipo) {
      final x = l.where((it) => it.tipo == tipo);
      return '$t: ${x.length} · ${_peso(_total(x))}';
    }

    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Almacenamiento'),
        content: Text('${linea('Videollamadas', 'video')}\n${linea('Llamadas de voz', 'voz')}\n${linea('Notas de audio', 'nota')}\n\nTotal: ${_peso(_total(l))}\n\n'
            'Las llamadas se guardan en tu NAS, en la carpeta "grabaciones" del servidor. Las notas nuevas se quedan en este móvil.'),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar'))],
      ),
    );
  }

  Future<void> nuevaNota() async {
    final ok = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => const _Grabadora());
    if (ok == true && mounted && !cargando) {
      setState(() => pestana = 3);
      cargar();
    }
  }

  Future<void> exportar() async {
    final l = items.where((it) => marcadas.contains(it.id)).toList();
    setState(() {
      seleccionando = false;
      marcadas.clear();
    });
    for (final it in l) {
      if (!mounted) return;
      await guardarEnMovil(it);
    }
  }

  void _marcar(_Item it) => setState(() => marcadas.contains(it.id) ? marcadas.remove(it.id) : marcadas.add(it.id));

  // ---------- Piezas de la ventana ----------
  Widget _enlace(IconData i, String t, VoidCallback f) => Flexible(
        child: InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(i, size: 13, color: _azul),
              const SizedBox(width: 2),
              Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Color(0xFF1D2B38)))),
            ]),
          ),
        ),
      );

  Widget _acciones(_Item it) => Row(children: [
        Expanded(
          child: Row(children: [
            _enlace(Icons.play_arrow, 'Reproducir', () => reproducir(it)),
            const SizedBox(width: 6),
            if (it.participantes.length > 1 && it.msg == null)
              _enlace(Icons.group, 'Participantes (${it.participantes.length + 1})', () => participantes(it))
            else if (it.msg != null)
              _enlace(Icons.article_outlined, 'Transcripción', () => transcripcion(it))
            else
              _enlace(Icons.article_outlined, 'Ver notas', () => verNotas(it)),
          ]),
        ),
        InkWell(onTap: () => opciones(it), child: const Icon(Icons.more_horiz, size: 18, color: _azul)),
      ]);

  Widget _botonPlay(_Item it, double lado) => InkWell(
        onTap: () => reproducir(it),
        customBorder: const CircleBorder(),
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF2F7F1F), width: 1.3),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9BE58B), Color(0xFF2E9420)]),
          ),
          child: Icon(Icons.play_arrow, color: Colors.white, size: lado * .7),
        ),
      );

  Widget _vista(_Item it) => GestureDetector(
        onTap: () => seleccionando ? _marcar(it) : reproducir(it),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Stack(fit: StackFit.expand, children: [
            if (it.tipo == 'video') ...[
              const ColoredBox(color: Color(0xFF2E3942)),
              _Miniatura(it.url!, key: ValueKey(it.id)),
              const Center(child: CircleAvatar(radius: 17, backgroundColor: Colors.black45, child: Icon(Icons.play_arrow, color: Colors.white, size: 24))),
              if (it.con.isNotEmpty) Positioned(left: 5, bottom: 4, child: Text(it.con, style: const TextStyle(color: Colors.white, fontSize: 10, shadows: [Shadow(blurRadius: 3)]))),
            ] else ...[
              const DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF4F9FD), Color(0xFFD3E4F1)]))),
              CustomPaint(painter: _Onda(it.id.hashCode)),
              Center(child: Icon(it.tipo == 'voz' ? Icons.phone_in_talk : Icons.mic, size: 42, color: const Color(0xFF3E6E96))),
            ],
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xCC3A4650), borderRadius: BorderRadius.circular(3)),
                child: Text(_duracion((duraciones[it.id] as num?)?.toInt()), style: const TextStyle(color: Colors.white, fontSize: 10.5)),
              ),
            ),
            if (favoritos.contains(it.id)) const Positioned(right: 4, top: 3, child: Icon(Icons.star, color: Color(0xFFF8C61B), size: 20)),
            if (seleccionando)
              Positioned(left: 4, top: 4, child: Icon(marcadas.contains(it.id) ? Icons.check_box : Icons.check_box_outline_blank, color: _azul, size: 24)),
          ]),
        ),
      );

  BoxDecoration _caja(_Item it) => BoxDecoration(
        color: marcadas.contains(it.id) ? const Color(0xFFDCEEFC) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _linea),
        boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 2))],
      );

  String _datos(_Item it) => '${_dia(it.fecha)} • ${_hora(it.fecha)} • ${_peso(it.bytes)}';

  Widget _tarjeta(_Item it) => GestureDetector(
        onTap: seleccionando ? () => _marcar(it) : null,
        onLongPress: () => opciones(it),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: _caja(it),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: SizedBox(width: double.infinity, child: _vista(it))),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo(it), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF111111))),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(_datos(it), style: const TextStyle(fontSize: 10.5, color: Color(0xFF4A5A6E)))),
                ]),
              ),
              const SizedBox(width: 4),
              _botonPlay(it, 28),
            ]),
            _acciones(it),
          ]),
        ),
      );

  Widget _fila(_Item it) => GestureDetector(
        onTap: seleccionando ? () => _marcar(it) : null,
        onLongPress: () => opciones(it),
        child: Container(
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.all(6),
          decoration: _caja(it),
          child: Row(children: [
            SizedBox(width: 92, height: 62, child: _vista(it)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo(it), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF111111))),
                Text(_datos(it), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF4A5A6E))),
                _acciones(it),
              ]),
            ),
            const SizedBox(width: 6),
            _botonPlay(it, 32),
          ]),
        ),
      );

  Widget _boton(IconData i, String t, VoidCallback? f, {bool activo = false}) => GestureDetector(
        onTap: f,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: activo ? const Color(0xFF3E7FB0) : const Color(0xFF9FB5C5)),
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: activo ? const [Color(0xFFCBE7F8), Color(0xFF8FC4E8)] : const [Color(0xFFFAFCFD), Color(0xFFDDE5EB)]),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 16, color: _azul),
            if (t.isNotEmpty) ...[const SizedBox(width: 4), Text(t, style: const TextStyle(fontSize: 12, color: Color(0xFF14283A)))],
          ]),
        ),
      );

  Widget _barra() => Row(children: [
        Expanded(
          child: SizedBox(
            height: 32,
            child: TextField(
              onChanged: (v) => setState(() => filtro = v),
              style: const TextStyle(fontSize: 13, color: Colors.black),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                hintText: 'Buscar en grabaciones...',
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF7B8A98)),
                suffixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF5A7D99)),
                suffixIconConstraints: const BoxConstraints(minWidth: 30),
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(5), borderSide: const BorderSide(color: _linea)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(5), borderSide: const BorderSide(color: _linea)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _boton(Icons.settings, 'Ajustes', ajustes),
        const SizedBox(width: 6),
        _boton(Icons.grid_view, '', () {
          setState(() => enLista = false);
          _guardarAjustes();
        }, activo: !enLista),
        _boton(Icons.view_list, '', () {
          setState(() => enLista = true);
          _guardarAjustes();
        }, activo: enLista),
      ]);

  Widget _contenido(double ancho) {
    final l = visibles;
    if (l.isEmpty) {
      return Center(
        child: cargando
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(20),
                child: Text(fallo.isNotEmpty ? fallo : 'No hay grabaciones en esta sección.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Color(0xFF4A5A6E))),
              ),
      );
    }
    if (enLista) return ListView.builder(padding: const EdgeInsets.only(top: 2), itemCount: l.length, itemBuilder: (_, i) => _fila(l[i]));
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(1, 2, 1, 6),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: ancho > 600 ? 3 : 2, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 188),
      itemCount: l.length,
      itemBuilder: (_, i) => _tarjeta(l[i]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFDCEBF3),
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
              child: LayoutBuilder(builder: (_, caja) {
                final e = caja.maxWidth / 726; // medidas sobre tu fondo
                Widget en(double x, double y, double w, double h, Widget c) => Positioned(left: x * e, top: y * e, width: w * e, height: h * e, child: c);
                Widget fondo(String n) => Image.asset('assets/imagenes/$n.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium);
                const cortes = [28.0, 193.0, 326.0, 460.0, 588.0, 698.0];
                final todos = items.where((it) => !ocultas.contains(it.id)).toList();
                return Stack(children: [
                  Positioned(left: 0, right: 0, top: 0, height: 262 * e + 1, child: fondo('gr_arriba')),
                  Positioned(left: 0, right: 0, top: 262 * e, bottom: 61 * e, child: fondo('gr_medio')),
                  Positioned(left: 0, right: 0, bottom: 0, height: 61 * e + 1, child: fondo('gr_abajo')),
                  en(648, 0, 66, 48, GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.pop(context),
                    child: Center(
                      child: Container(
                        width: 48 * e,
                        height: 28 * e,
                        decoration: BoxDecoration(color: const Color(0xFFC93A24), border: Border.all(color: Colors.white), borderRadius: BorderRadius.circular(3)),
                        child: Icon(Icons.close, color: Colors.white, size: 24 * e),
                      ),
                    ),
                  )),
                  // Pestañas (zona táctil, brillo de la elegida y cantidad)
                  for (var i = 0; i < 5; i++)
                    en(cortes[i], 180, cortes[i + 1] - cortes[i], 76, GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => pestana = i),
                      child: Container(
                        alignment: Alignment.bottomCenter,
                        decoration: pestana == i
                            ? BoxDecoration(color: const Color(0x332F8FD0), border: Border.all(color: const Color(0xFF5B93BC)), borderRadius: BorderRadius.circular(5))
                            : null,
                        child: i == 4 ? null : Text('(${todos.where((it) => _enPestana(it, i)).length})', style: TextStyle(fontSize: 20 * e, height: 1.1, color: const Color(0xFF4A5A6E))),
                      ),
                    )),
                  Positioned(
                    left: 20 * e,
                    right: 20 * e,
                    top: 264 * e,
                    bottom: 66 * e,
                    child: Column(children: [
                      _barra(),
                      const SizedBox(height: 6),
                      Expanded(child: _contenido(caja.maxWidth)),
                      const Divider(height: 8, color: _linea),
                      InkWell(
                        onTap: almacenamiento,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                              pendientes > 0
                                  ? 'Subiendo grabación al NAS...'
                                  : '${const ['Todo', 'Videollamadas', 'Llamadas', 'Notas de audio', 'Favoritos'][pestana]}: ${_peso(_total(todos.where((it) => _enPestana(it, pestana))))} • ${todos.where((it) => _enPestana(it, pestana)).length} archivos',
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF1D2B38))),
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: seleccionando
                              ? [
                                  _boton(Icons.close, 'Cancelar', () => setState(() {
                                        seleccionando = false;
                                        marcadas.clear();
                                      })),
                                  const SizedBox(width: 6),
                                  _boton(Icons.download, 'Guardar seleccionadas (${marcadas.length})', marcadas.isEmpty ? null : exportar, activo: true),
                                ]
                              : [
                                  _boton(Icons.folder_open, 'Carpeta en el NAS', almacenamiento),
                                  const SizedBox(width: 6),
                                  _boton(Icons.upload_file, 'Exportar grabaciones', () => setState(() => seleccionando = true)),
                                  const SizedBox(width: 6),
                                  _boton(Icons.mic, 'Grabar nueva nota', nuevaNota),
                                ],
                        ),
                      ),
                    ]),
                  ),
                ]);
              }),
            ),
          ),
        ),
      );
}

// Primer fotograma de una videollamada
class _Miniatura extends StatefulWidget {
  final String url;
  const _Miniatura(this.url, {super.key});
  @override
  State<_Miniatura> createState() => _MiniaturaState();
}

class _MiniaturaState extends State<_Miniatura> {
  late final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse('https://$host${widget.url}'), httpHeaders: {'Authorization': 'Bearer $token'});
  bool listo = false;

  @override
  void initState() {
    super.initState();
    c.initialize().then((_) {
      if (mounted) setState(() => listo = true);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => listo
      ? FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)))
      : const SizedBox();
}

// Dibujo de onda de sonido
class _Onda extends CustomPainter {
  final int semilla;
  _Onda(this.semilla);

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0x776F93B3)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    var n = semilla & 0x7fffffff;
    for (var x = 8.0; x < s.width - 6; x += 4) {
      if ((x - s.width / 2).abs() < 28) continue;
      n = (n * 1103515245 + 12345) & 0x7fffffff;
      final h = 2 + (n >> 16) % (s.height * .5).toInt().clamp(4, 200);
      canvas.drawLine(Offset(x, (s.height - h) / 2), Offset(x, (s.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(covariant _Onda old) => old.semilla != semilla;
}

// Grabar una nota de audio nueva
class _Grabadora extends StatefulWidget {
  const _Grabadora();
  @override
  State<_Grabadora> createState() => _GrabadoraState();
}

class _GrabadoraState extends State<_Grabadora> {
  final g = AudioRecorder();
  Timer? reloj;
  int seg = 0;
  bool grabando = false, guardada = false;
  String aviso_ = 'Preparando el micrófono...';

  @override
  void initState() {
    super.initState();
    _empezar();
  }

  Future<void> _empezar() async {
    try {
      if (!await sinSonido(() => g.hasPermission())) throw 'Falta el permiso del micrófono.';
      final d = DateTime.now();
      final nombre = '${d.year}${_dos(d.month)}${_dos(d.day)}-${_dos(d.hour)}${_dos(d.minute)}${_dos(d.second)}-nota.m4a';
      final ruta = '${(await carpetaApp('notas')).path}/$nombre';
      if (!mounted) return;
      await g.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, numChannels: 1), path: ruta);
      if (!mounted) return;
      setState(() => grabando = true);
      reloj = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seg++));
    } catch (e) {
      if (mounted) setState(() => aviso_ = 'No se pudo grabar: $e');
    }
  }

  Future<void> _guardar() async {
    guardada = true;
    reloj?.cancel();
    try {
      await g.stop();
    } catch (_) {}
    if (mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    reloj?.cancel();
    final grabador = g;
    final descartar = !guardada;
    () async {
      try {
        if (descartar) await grabador.cancel();
        await grabador.dispose();
      } catch (_) {}
    }();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Nueva nota de audio'),
        content: Row(children: [
          Icon(Icons.mic, color: grabando ? Colors.red : Colors.grey, size: 30),
          const SizedBox(width: 10),
          Expanded(child: Text(grabando ? 'Grabando  ${_dos(seg ~/ 60)}:${_dos(seg % 60)}' : aviso_)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          TextButton(onPressed: grabando ? _guardar : null, child: const Text('Guardar')),
        ],
      );
}

// Reproductor de las notas guardadas en el móvil
class _Reproductor extends StatefulWidget {
  final String titulo, ruta;
  const _Reproductor(this.titulo, this.ruta);
  @override
  State<_Reproductor> createState() => _ReproductorState();
}

class _ReproductorState extends State<_Reproductor> {
  final p = AudioPlayer();
  final subs = <StreamSubscription>[];
  Duration pos = Duration.zero, dur = Duration.zero;
  bool sonando = false;
  double velocidad = 1;

  @override
  void initState() {
    super.initState();
    subs.add(p.onDurationChanged.listen((d) => setState(() => dur = d)));
    subs.add(p.onPositionChanged.listen((d) => setState(() => pos = d)));
    subs.add(p.onPlayerStateChanged.listen((s) => setState(() => sonando = s == PlayerState.playing)));
    p.play(DeviceFileSource(widget.ruta));
  }

  @override
  void dispose() {
    for (final s in subs) {
      s.cancel();
    }
    p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = dur.inMilliseconds.toDouble();
    return AlertDialog(
      title: Text(widget.titulo),
      content: Row(children: [
        IconButton(
            icon: Icon(sonando ? Icons.pause : Icons.play_arrow),
            onPressed: () async {
              if (sonando) return p.pause();
              await p.play(DeviceFileSource(widget.ruta), position: pos >= dur ? Duration.zero : pos);
              await p.setPlaybackRate(velocidad);
            }),
        Expanded(
          child: Slider(
            value: pos.inMilliseconds.toDouble().clamp(0, total > 0 ? total : 0).toDouble(),
            max: total > 0 ? total : 1,
            onChanged: (v) => p.seek(Duration(milliseconds: v.toInt())),
          ),
        ),
        Text(_duracion(dur.inMilliseconds)),
      ]),
      actions: [
        for (final v in const [1.0, 1.5, 2.0])
          TextButton(
              onPressed: () {
                setState(() => velocidad = v);
                if (sonando) p.setPlaybackRate(v);
              },
              child: Text(v == 1.5 ? '1,5x' : '${v.toInt()}x',
                  style: TextStyle(fontWeight: velocidad == v ? FontWeight.bold : FontWeight.normal, decoration: velocidad == v ? TextDecoration.underline : null))),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
      ],
    );
  }
}
