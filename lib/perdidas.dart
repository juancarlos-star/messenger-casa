import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  String fecha(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t);
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(d.day)}/${dos(d.month)}/${d.year}  •  ${dos(d.hour)}:${dos(d.minute)}:${dos(d.second)}';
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

  Widget boton(String texto, IconData ic, Color a, Color b, Color bordeC, VoidCallback f, {Color txt = Colors.white}) => InkWell(
        onTap: f,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: bordeC),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, size: 16, color: txt),
            const SizedBox(width: 5),
            Text(texto, style: TextStyle(color: txt, fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
        ),
      );

  Widget tarjeta(Map e) {
    final u = '${e['de']}';
    final c = contacto(u);
    final estado = '${c?['status'] ?? 'offline'}';
    final nueva = e['leida'] != true;
    final video = e['video'] == true;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: nueva ? const Color(0xFFE0443A) : borde, width: nueva ? 1.4 : 1),
      ),
      padding: const EdgeInsets.all(10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Avatar(u, (c?['avatar'] ?? 0) as int, 64, estado),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 3, children: [
              Text(nombre(u), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: azulOscuro)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: colorEstado(estado))),
                child: Text(estadoTexto(estado), style: TextStyle(fontSize: 11, color: colorEstado(estado), fontWeight: FontWeight.w600)),
              ),
              if (nueva)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  color: const Color(0xFFD9382C),
                  child: const Text('NUEVA', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Icon(video ? Icons.videocam : Icons.call_missed, size: 16, color: const Color(0xFFD9382C)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(video ? 'Videollamada perdida' : 'Llamada de voz perdida',
                    style: const TextStyle(color: Color(0xFFD9382C), fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ]),
            const SizedBox(height: 2),
            Text(fecha(e['t'] as int), style: const TextStyle(fontSize: 12, color: Color(0xFF5A6B7B))),
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 104,
          child: Column(children: [
            boton('Rellamar', Icons.call, const Color(0xFF7BD35C), const Color(0xFF3E9E2A), const Color(0xFF2F7F1F), () => rellamar(e)),
            const SizedBox(height: 6),
            boton('Ir al chat', Icons.chat_bubble, const Color(0xFFEAF4FC), const Color(0xFFBBD8EE), borde, () => irAlChat(e), txt: azulOscuro),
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
        child: Container(
          height: 34,
          alignment: Alignment.center,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: borde),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sel ? [const Color(0xFFA9D5F2), const Color(0xFF6FB5E4)] : [Colors.white, const Color(0xFFE3EFF8)],
            ),
          ),
          child: Text(t, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: azulOscuro)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final lista = visibles;
    final nNuevas = items.where((e) => e['leida'] != true).length;
    return Scaffold(
      backgroundColor: const Color(0xFFDDEBF7),
      body: MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.noScaling),
        child: Column(children: [
          Container(
            padding: EdgeInsets.only(top: mq.viewPadding.top + 8, left: 8, right: 10, bottom: 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6CC3F0), Color(0xFF3BB2EA)]),
            ),
            child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
              Image.asset('assets/imagenes/ic_perdidas.png', width: 34, height: 34),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Llamadas perdidas', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              ),
              if (nNuevas > 0)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFD9382C), borderRadius: BorderRadius.circular(10)),
                  child: Text('$nNuevas', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 4, 8),
            child: Row(children: [
              pestanaBtn('Todas (${_cuenta(null)})', 0),
              pestanaBtn('Audio (${_cuenta(false)})', 1),
              pestanaBtn('Video (${_cuenta(true)})', 2),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Row(children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    onChanged: (v) => setState(() => filtro = v),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Buscar por nombre...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(5), borderSide: const BorderSide(color: borde)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(5), borderSide: const BorderSide(color: borde)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: nNuevas == 0
                    ? null
                    : () async {
                        await Perdidas.marcarLeidas();
                        refrescar();
                      },
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: borde),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFD9E9F6)]),
                  ),
                  child: Text('Marcar leídas',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: nNuevas == 0 ? Colors.grey : azulOscuro)),
                ),
              ),
            ]),
          ),
          Expanded(
            child: lista.isEmpty
                ? Center(
                    child: Text(cargando ? 'Buscando llamadas perdidas...' : 'No hay llamadas perdidas.',
                        style: const TextStyle(color: Color(0xFF5A6B7B), fontSize: 15)),
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(top: 2, bottom: mq.viewPadding.bottom + 10),
                    itemCount: lista.length,
                    itemBuilder: (_, i) => tarjeta(lista[i]),
                  ),
          ),
        ]),
      ),
    );
  }
}
