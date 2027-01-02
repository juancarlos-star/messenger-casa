import 'package:flutter/material.dart';
import 'barra.dart';
import 'main.dart';

class PantallaChats extends StatefulWidget {
  const PantallaChats({super.key});
  @override
  State<PantallaChats> createState() => _Chats();
}

class _Chats extends State<PantallaChats> {
  List todos = [];
  final ultimo = <String, Map>{};
  String busca = '', filtro = 'Todos';
  bool cargando = true;
  static const azul = Color(0xFF07135A);

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final l = [...await api('GET', 'contacts') as List];
      try {
        l.addAll(await api('GET', 'groups') as List);
      } catch (_) {}
      await Future.wait(l.map((c) async {
        try {
          // Leer así no marca nada como leído
          final m = await api('GET', 'messages/${c['username']}?limit=1') as List;
          if (m.isNotEmpty) ultimo['${c['username']}'] = m.last as Map;
        } catch (_) {}
      }));
      todos = l;
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => cargando = false);
  }

  int fecha(dynamic c) => (ultimo['${c['username']}']?['created_at'] ?? 0) as int;

  String hora(int t) {
    if (t == 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(t), h = DateTime.now();
    final dias = DateTime(h.year, h.month, h.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (dias == 0) return '${d.hour}:${'${d.minute}'.padLeft(2, '0')}';
    if (dias == 1) return 'Ayer';
    if (dias < 7) return const ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'][d.weekday - 1];
    return '${d.day}/${d.month}';
  }

  String resumen(Map? m) {
    if (m == null) return '';
    if (m['deleted'] != null && m['deleted'] != false && m['deleted'] != 0) return 'Mensaje eliminado';
    final t = '${m['type']}';
    if (t == 'audio' || t == 'voice') return '🎤 Mensaje de voz';
    if (t == 'image') return '📷 Foto';
    if (t == 'video') return '🎬 Vídeo';
    if (t == 'file') return '📎 Archivo';
    return '${m['text'] ?? ''}';
  }

  Future<void> abrir(dynamic c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
    cargar();
  }

  void nuevo() => showModalBottomSheet(
        context: context,
        builder: (d) => ListView(children: [
          const ListTile(title: Text('Nueva conversación', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final c in todos)
            ListTile(
              leading: Avatar('${c['username']}', (c['avatar'] ?? 0) as int, 40, '${c['status']}'),
              title: Text('${c['display_name']}'),
              onTap: () {
                Navigator.pop(d);
                abrir(c);
              },
            ),
        ]),
      );

  Future<void> opciones(String v) async {
    if (v == 'leer') {
      for (final c in todos.where((c) => (c['unread'] ?? 0) > 0)) {
        try {
          await api('POST', 'messages/${c['username']}/read');
        } catch (_) {}
      }
    }
    cargar();
  }

  @override
  Widget build(BuildContext context) {
    final ver = todos.where((c) {
      if (!'${c['display_name']} ${resumen(ultimo['${c['username']}'])}'.toLowerCase().contains(busca.toLowerCase())) return false;
      if (filtro == 'No leídos') return (c['unread'] ?? 0) > 0;
      if (filtro == 'En línea') return c['group'] != true && c['status'] != 'offline';
      if (filtro == 'Grupos') return c['group'] == true;
      return busca.isNotEmpty || fecha(c) > 0;
    }).toList()
      ..sort((a, b) => fecha(b).compareTo(fecha(a)));

    return Scaffold(
      backgroundColor: const Color(0xFFD6ECFF),
      resizeToAvoidBottomInset: false,
      body: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: LayoutBuilder(builder: (_, caja) {
          final a = caja.maxWidth / 672, b = caja.maxHeight / 1456, k = a < b ? a : b;
          Widget en(double x, double y, double w, double h, Widget hijo) =>
              Positioned(left: x * k, top: y * k, width: w * k, height: h * k, child: hijo);
          TextStyle letra(double t, [FontWeight p = FontWeight.w400]) =>
              TextStyle(fontFamily: 'Nunito', fontSize: t * k, fontWeight: p, color: azul);

          Widget fila(dynamic c) {
            final n = (c['unread'] ?? 0) as int;
            return Container(
              height: 132 * k,
              margin: EdgeInsets.only(bottom: 8 * k),
              decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/imagenes/globo_chat.png'), fit: BoxFit.fill)),
              child: InkWell(
                onTap: () => abrir(c),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18 * k),
                  child: Row(children: [
                    c['group'] == true
                        ? Image.asset('assets/imagenes/grupo.png', width: 108 * k, height: 108 * k)
                        : Avatar('${c['username']}', (c['avatar'] ?? 0) as int, 112 * k, '${c['status']}'),
                    SizedBox(width: 24 * k),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${c['display_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: letra(33, FontWeight.w800)),
                        Text(resumen(ultimo['${c['username']}']), maxLines: 1, overflow: TextOverflow.ellipsis, style: letra(27)),
                      ]),
                    ),
                    Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(hora(fecha(c)), style: letra(23)),
                      if (n > 0)
                        CircleAvatar(radius: 20 * k, backgroundColor: const Color(0xFF0A68F5),
                            child: Text('$n', style: letra(22, FontWeight.w800).copyWith(color: Colors.white))),
                    ]),
                  ]),
                ),
              ),
            );
          }

          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 672 * k,
              height: 1456 * k,
              child: Stack(children: [
                Positioned.fill(child: Image.asset('assets/imagenes/fondo_chats.jpg', fit: BoxFit.fill)),
                en(515, 95, 80, 72, InkWell(onTap: nuevo)),
                en(605, 95, 60, 72, PopupMenuButton<String>(
                  onSelected: opciones,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'leer', child: Text('Marcar todo como leído')),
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
                        contentPadding: EdgeInsets.all(12 * k), hintText: 'Buscar conversaciones…', hintStyle: letra(27)),
                  ),
                )),
                en(578, 210, 78, 76, PopupMenuButton<String>(
                  tooltip: 'Filtrar',
                  initialValue: filtro,
                  onSelected: (v) => setState(() => filtro = v),
                  itemBuilder: (_) => [for (final f in ['Todos', 'No leídos', 'En línea', 'Grupos']) PopupMenuItem(value: f, child: Text(f))],
                  child: const SizedBox.expand(),
                )),
                en(16, 355, 640, 885, cargando
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: cargar,
                        child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
                          for (final c in ver) fila(c),
                          if (ver.isEmpty) Center(child: Text('No hay conversaciones', style: letra(27))),
                        ]),
                      )),
                en(8, 1250, 656, 126, BarraMenu(1, (i) {
                  if (i != 1) Navigator.pop(context, i);
                })),
              ]),
            ),
          );
        }),
      ),
    );
  }
}
