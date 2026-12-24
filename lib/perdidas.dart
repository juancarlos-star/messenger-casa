import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'llamada.dart';
import 'main.dart';

// ---------- Historial de llamadas perdidas (se guarda en el móvil) ----------
class Perdidas {
  static final ValueNotifier<int> nuevas = ValueNotifier(0);
  static final Map<String, Map> _h = {};
  static String _dueno = '';

  static String get _clave => 'perdidas_hist_$yo';

  static Future<void>? _carga;

  static Future<void> _asegurar() {
    if (_dueno != yo) {
      _dueno = yo;
      _h.clear();
      _carga = _leer();
    }
    return _carga ?? Future.value();
  }

  static Future<void> _leer() async {
    try {
      final t = (await SharedPreferences.getInstance()).getString(_clave);
      if (t != null) {
        for (final e in jsonDecode(t) as List) {
          _h['${e['de']}|${e['t']}'] = Map.from(e);
        }
      }
    } catch (_) {}
    _contar();
  }

  static void _contar() => nuevas.value = _h.values.where((e) => e['leida'] != true).length;

  static Future<void> _guardar() async {
    _contar();
    try {
      final l = _h.values.toList()..sort((a, b) => (b['t'] as int).compareTo(a['t'] as int));
      await (await SharedPreferences.getInstance()).setString(_clave, jsonEncode(l.take(300).toList()));
    } catch (_) {}
  }

  static Future<void> iniciar() => _asegurar().then((_) {});

  // Las que el servidor da como pendientes entran como NUEVAS; las rebuscadas en los chats, como leídas
  static Future<void> fusionar(List items, {required bool leidas}) async {
    await _asegurar();
    var cambio = false;
    for (final p in items) {
      final de = '${p['de']}', texto = '${p['text']}';
      final t = p['created_at'];
      if (t is! int) continue;
      final k = '$de|$t';
      if (_h.containsKey(k)) continue;
      _h[k] = {'de': de, 't': t, 'video': texto.contains('Video'), 'leida': leidas};
      cambio = true;
    }
    if (cambio) await _guardar();
  }

  static Future<List<Map>> todas() async {
    await _asegurar();
    final l = _h.values.toList()..sort((a, b) => (b['t'] as int).compareTo(a['t'] as int));
    return l;
  }

  static Future<void> marcarLeidas({String? de}) async {
    await _asegurar();
    for (final e in _h.values) {
      if (de == null || e['de'] == de) e['leida'] = true;
    }
    await _guardar();
  }

  // Busca en el chat de cada contacto las llamadas perdidas antiguas que el servidor ya no da como pendientes
  static Future<void> rebuscar(List contactos) async {
    for (final c in contactos) {
      if (c['group'] == true) continue;
      try {
        final r = await api('GET', 'messages/${c['username']}?limit=200') as List;
        await fusionar(
          r
              .where((m) => m['from'] != yo && ('${m['text']}' == '📞 Llamada perdida' || '${m['text']}' == '📹 Videollamada perdida'))
              .toList(),
          leidas: true,
        );
      } catch (_) {}
    }
  }
}

// ---------- Ventana con la lista de llamadas perdidas ----------
class VentanaPerdidas extends StatefulWidget {
  final List contactos;
  const VentanaPerdidas(this.contactos, {super.key});
  @override
  State<VentanaPerdidas> createState() => _VentanaPerdidas();
}

class _VentanaPerdidas extends State<VentanaPerdidas> {
  List<Map> items = [];
  int pestana = 0; // 0 todas, 1 audio, 2 video
  String filtro = '';
  bool cargando = true;

  static const azulOscuro = Color(0xFF0B2A47);
  static const borde = Color(0xFF9DB7D5);

  @override
  void initState() {
    super.initState();
    refrescar();
    Perdidas.rebuscar(widget.contactos).then((_) => refrescar(fin: true));
  }

  Future<void> refrescar({bool fin = false}) async {
    final l = await Perdidas.todas();
    if (mounted) setState(() {
      items = l;
      if (fin) cargando = false;
    });
  }

  Map? contacto(String u) {
    for (final c in widget.contactos) {
      if (c['username'] == u) return c;
    }
    return null;
  }

  String nombre(String u) => '${contacto(u)?['display_name'] ?? u}';

  // 19/12 0:57 (Hace unos momentos): la parte entre paréntesis solo en la última hora
  String fecha(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t);
    String dos(int n) => n.toString().padLeft(2, '0');
    final base = '${dos(d.day)}/${dos(d.month)} ${d.hour}:${dos(d.minute)}';
    final min = DateTime.now().difference(d).inMinutes;
    if (min < 0 || min >= 60) return base;
    return '$base (${min < 2 ? 'Hace unos momentos' : 'Hace $min min'})';
  }

  String estadoTexto(String? s) => switch (s) {
        'available' => 'Conectado',
        'busy' => 'Ocupado',
        'away' => 'Ausente',
        _ => 'Desconectado',
      };

  int _cuenta(bool? video) => items.where((e) => video == null || (e['video'] == true) == video).length;

  List<Map> get visibles => items.where((e) {
        if (pestana == 1 && e['video'] == true) return false;
        if (pestana == 2 && e['video'] != true) return false;
        return nombre('${e['de']}').toLowerCase().contains(filtro.toLowerCase()) || '${e['de']}'.toLowerCase().contains(filtro.toLowerCase());
      }).toList();

  Future<void> rellamar(Map e) async {
    final c = contacto('${e['de']}');
    if (c == null) return;
    if (c['status'] == 'offline') {
      aviso(context, 'No está conectado.');
      return;
    }
    await Perdidas.marcarLeidas(de: '${e['de']}');
    if (!mounted) return;
    Navigator.pop(context);
    llamar('${c['username']}', '${c['display_name']}', e['video'] == true);
  }

  Future<void> irAlChat(Map e) async {
    final c = contacto('${e['de']}');
    if (c == null) return;
    await Perdidas.marcarLeidas(de: '${e['de']}');
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
    refrescar();
  }

  static const _azulTxt = Color(0xFF1D5E94);
  static const _rojo = Color(0xFFC62828);

  Widget tarjeta(Map e) {
    final u = '${e['de']}';
    final c = contacto(u);
    final estado = '${c?['status'] ?? 'offline'}';
    final video = e['video'] == true;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1ECF5)),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Avatar(u, (c?['avatar'] ?? 0) as int, 72, estado),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nombre(u), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Color(0xFF1A1A1A))),
            const SizedBox(height: 4),
            Row(children: [
              Icon(video ? Icons.missed_video_call : Icons.phone_missed, size: 20, color: _rojo),
              const SizedBox(width: 5),
              Flexible(
                child: Text(video ? 'Videollamada perdida' : 'Llamada perdida',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _rojo, fontWeight: FontWeight.w500, fontSize: 16)),
              ),
            ]),
            const SizedBox(height: 3),
            Text(fecha(e['t'] as int), style: const TextStyle(fontSize: 14, color: Color(0xFF5A6B7B))),
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: anchoBtn,
          child: Column(children: [
            imgBtn('pf_rellamar.png', () => rellamar(e)),
            const SizedBox(height: 8),
            imgBtn('pf_chat.png', () => irAlChat(e)),
          ]),
        ),
      ]),
    );
  }

  double anchoBtn = 112;

  Widget imgBtn(String n, VoidCallback f) => GestureDetector(
        onTap: f,
        behavior: HitTestBehavior.opaque,
        child: Image.asset('assets/imagenes/$n', width: anchoBtn, fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium),
      );

  // Las pestañas son tus imágenes; la elegida lleva un brillo azul y las demás van algo más apagadas
  Widget pestanaBtn(String n, int i, {int? cuenta}) {
    final sel = pestana == i;
    Widget im = Image.asset('assets/imagenes/$n', fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium);
    if (!sel) {
      im = Opacity(
        opacity: .82,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            .75, .2, .05, 0, 0, //
            .15, .8, .05, 0, 0,
            .15, .2, .65, 0, 8,
            0, 0, 0, 1, 0,
          ]),
          child: im,
        ),
      );
    }
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => pestana = i),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                boxShadow: sel ? const [BoxShadow(color: Color(0x888FD0F2), blurRadius: 10, spreadRadius: 1)] : null,
              ),
              child: im,
            ),
            if (cuenta != null && cuenta > 0)
              Positioned(
                right: 4,
                top: -2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFD32F2F), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white, width: 1.5)),
                  child: Text('$cuenta', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> abrirBlog() async {
    try {
      await launchUrl(Uri.parse('https://jctecnologia.xyz'), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final esc = w / 756; // tu maqueta mide 756 de ancho
    anchoBtn = (w * 0.235).clamp(96.0, 150.0);
    final lista = visibles;
    final nNuevas = items.where((e) => e['leida'] != true).length;
    final altoCab = 312 * esc;
    return Scaffold(
      backgroundColor: const Color(0xFFEAF4FB),
      body: MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.noScaling),
        child: Column(children: [
          // Cabecera con tu fondo, flecha, menú y las tres pestañas
          SizedBox(
            width: w,
            height: altoCab,
            child: Stack(children: [
              Positioned.fill(child: Image.asset('assets/imagenes/pf_cab.jpg', fit: BoxFit.fill, filterQuality: FilterQuality.high)),
              Positioned(left: 96 * esc, top: 110 * esc, width: 380 * esc, child: Image.asset('assets/imagenes/pf_logo_perdidas.png', fit: BoxFit.fitWidth, filterQuality: FilterQuality.high)),
              Positioned(
                left: 0,
                top: 145 * esc - 24,
                child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.chevron_left, color: Colors.white, size: 36)),
              ),
              Positioned(
                right: 4,
                top: 145 * esc - 24,
                child: PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.white, size: 30),
                  onSelected: (_) async {
                    await Perdidas.marcarLeidas();
                    refrescar();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(value: 'leidas', enabled: nNuevas > 0, child: const Text('Marcar todas como leídas')),
                  ],
                ),
              ),
              Positioned(
                left: 24 * esc,
                right: 24 * esc,
                top: 222 * esc,
                height: 66 * esc,
                child: Row(children: [
                  pestanaBtn('pf_todas.png', 0, cuenta: _cuenta(null)),
                  pestanaBtn('pf_voz.png', 1),
                  pestanaBtn('pf_video.png', 2),
                ]),
              ),
            ]),
          ),
          // Cuerpo con tu fondo
          Expanded(
            child: Stack(children: [
              Positioned.fill(child: Image.asset('assets/imagenes/pf_cuerpo.jpg', fit: BoxFit.fill, filterQuality: FilterQuality.high)),
              Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: SizedBox(
                    height: 48,
                    child: TextField(
                      onChanged: (v) => setState(() => filtro = v),
                      style: const TextStyle(fontSize: 17),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF4F9FD),
                        hintText: 'Buscar en llamadas...',
                        hintStyle: const TextStyle(color: Color(0xFF6B7B8B), fontSize: 17),
                        suffixIcon: const Icon(Icons.search, size: 26, color: Color(0xFF4A5C6E)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borde, width: 1.2)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borde, width: 1.2)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF55BEEF), width: 1.6)),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: lista.isEmpty
                      ? Center(
                          child: Text(cargando ? 'Buscando llamadas perdidas...' : 'No hay llamadas perdidas.',
                              style: const TextStyle(color: Color(0xFF5A6B7B), fontSize: 16)),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(top: 2, bottom: 6),
                          itemCount: lista.length,
                          itemBuilder: (_, i) => tarjeta(lista[i]),
                        ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 2, 24, mq.viewPadding.bottom + 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Publicidad', style: TextStyle(fontSize: 15, color: Color(0xFF4F6B85))),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: abrirBlog,
                      child: Container(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: borde, width: 1.2), color: Colors.white),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset('assets/imagenes/pub_blog.jpg', width: double.infinity, fit: BoxFit.fitWidth),
                      ),
                    ),
                  ]),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
