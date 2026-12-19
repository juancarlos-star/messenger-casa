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

  Widget boton(String texto, IconData ic, List<Color> grad, Color bordeC, Color txt, Color icono, VoidCallback f) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: bordeC, width: 1.2),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad, stops: const [0, .5, .52, 1]),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, size: 20, color: icono),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(color: txt, fontWeight: FontWeight.w600, fontSize: 16)),
          ]),
        ),
      );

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
          width: 112,
          child: Column(children: [
            boton('Rellamar', Icons.call, const [Color(0xFF7ED65F), Color(0xFF4DB237), Color(0xFF3FA52C), Color(0xFF52BA3C)], const Color(0xFF2F7F1F), Colors.white, Colors.white, () => rellamar(e)),
            const SizedBox(height: 8),
            boton('Chat', Icons.chat_bubble, const [Color(0xFFF4FAFE), Color(0xFFD9ECF9), Color(0xFFC3E0F4), Color(0xFFD6EBF8)], const Color(0xFF8FB6D6), _azulTxt, const Color(0xFF2F8ACB), () => irAlChat(e)),
          ]),
        ),
      ]),
    );
  }

  Widget pestanaBtn(String t, int i) {
    final sel = pestana == i;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => pestana = i),
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: sel ? const Color(0xFF8FD0F2) : const Color(0xFFB7CCDD), width: sel ? 2.5 : 1.2),
            boxShadow: sel ? const [BoxShadow(color: Color(0x668FD0F2), blurRadius: 6)] : null,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sel ? const [Color(0xFFFFFFFF), Color(0xFFE3F3FC)] : const [Color(0xFFF1F8FD), Color(0xFFD8E8F4)],
            ),
          ),
          child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: azulOscuro)),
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
    final lista = visibles;
    final nNuevas = items.where((e) => e['leida'] != true).length;
    return Scaffold(
      backgroundColor: const Color(0xFFEAF4FB),
      body: MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.noScaling),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD9ECF9), Color(0xFFF4FAFE)]),
          ),
          child: Column(children: [
            Container(
              padding: EdgeInsets.only(top: mq.viewPadding.top + 6, left: 4, right: 4, bottom: 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF55BEEF), Color(0xFF8ED3F5)]),
              ),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.chevron_left, color: Colors.white, size: 38)),
                Image.asset('assets/imagenes/ic_perdidas.png', width: 42, height: 42),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Llamadas perdidas',
                      style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w600, shadows: [Shadow(color: Color(0x66005A8C), blurRadius: 3, offset: Offset(0, 1))])),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.white, size: 30),
                  onSelected: (_) async {
                    await Perdidas.marcarLeidas();
                    refrescar();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(value: 'leidas', enabled: nNuevas > 0, child: const Text('Marcar todas como leídas')),
                  ],
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
              child: Row(children: [
                pestanaBtn('Todas (${_cuenta(null)})', 0),
                pestanaBtn('Voz', 1),
                pestanaBtn('Video', 2),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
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
                const Text('Publicidad', style: TextStyle(fontSize: 15, color: Color(0xFF6B7B8B))),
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
        ),
      ),
    );
  }
}
