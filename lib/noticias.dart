import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xml/xml.dart';
import 'llamada.dart' show nav;
import 'main.dart';
import 'push.dart';

// ---------- Noticias en español, por categorías ----------
// Las categorías elegidas son las que se ven y las que avisan (temas de Firebase "noticias_<id>").
const _pais = 'https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com';
const _mundo = 'https://e00-elmundo.uecdn.es/elmundo/rss';
const _veinte = 'https://www.20minutos.es/rss';
String _google(String q) => 'https://news.google.com/rss/search?q=${Uri.encodeQueryComponent('$q when:2d')}&hl=es&gl=ES&ceid=ES:es';

final categorias = <String, (String, List<String>)>{
  'cultura': ('Cultura', ['$_pais/section/cultura/portada', '$_mundo/cultura.xml']),
  'tecnologia': ('Tecnología', ['$_pais/section/tecnologia/portada', 'https://www.xataka.com/feedburner.xml']),
  'informatica': ('Informática', ['https://www.genbeta.com/feedburner.xml']),
  'salud': ('Salud', ['$_veinte/salud/']),
  'economia': ('Economía', ['$_veinte/economia/', '$_mundo/economia.xml']),
  'sucesos': ('Sucesos', ['$_veinte/#sucesos', '$_pais/section/espana/portada#sucesos']),
  'deportes': ('Deportes', ['$_veinte/deportes/']),
  'hogar': ('Hogar', ['$_veinte/vivienda/', _google('hogar consejos casa')]),
};
const _portada = ['$_pais/portada', '$_mundo/portada.xml'];

Future<Set<String>> leerElegidas() async {
  final p = await SharedPreferences.getInstance();
  return (p.getString('noticias') ?? '').split(',').where(categorias.containsKey).toSet();
}

// Apunta este móvil a los avisos de las categorías elegidas y lo borra del resto
Future<void> sincronizarNoticias() async {
  if (!pushListo) return;
  try {
    final elegidas = await leerElegidas();
    for (final id in categorias.keys) {
      final m = FirebaseMessaging.instance;
      elegidas.contains(id) ? await m.subscribeToTopic('noticias_$id') : await m.unsubscribeFromTopic('noticias_$id');
    }
  } catch (_) {} // sin conexión: se reintenta la próxima vez
}

bool _escuchando = false;

// Al tocar el aviso de una noticia se abre la sección
void escucharAvisosNoticias() {
  if (!pushListo || _escuchando) return;
  _escuchando = true;
  void abrir(RemoteMessage? m) {
    if (m == null || token.isEmpty) return;
    if (!(m.from ?? '').startsWith('/topics/noticias_') && m.data['tipo'] != 'noticia') return;
    nav.currentState?.push(MaterialPageRoute(builder: (_) => const Noticias()));
  }

  FirebaseMessaging.onMessageOpenedApp.listen(abrir);
  FirebaseMessaging.instance.getInitialMessage().then(abrir);
}

class Noticia {
  final String titulo, enlace, fuente;
  final DateTime? fecha;
  Noticia(this.titulo, this.enlace, this.fuente, this.fecha);
}

// Fechas de RSS ("Wed, 30 Dec 2026 10:00:00 +0100") y de Atom (ISO)
DateTime? _fecha(String t) {
  final iso = DateTime.tryParse(t.trim());
  if (iso != null) return iso.toLocal();
  final m = RegExp(r'(\d{1,2}) (\w{3}) (\d{4}) (\d\d):(\d\d)(?::(\d\d))?\s*([+-]\d{4})?').firstMatch(t);
  if (m == null) return null;
  const meses = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final mes = meses.indexOf(m[2]!) + 1;
  if (mes == 0) return null;
  var d = DateTime.utc(int.parse(m[3]!), mes, int.parse(m[1]!), int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6] ?? '0'));
  final z = m[7];
  if (z != null) {
    final desfase = Duration(hours: int.parse(z.substring(1, 3)), minutes: int.parse(z.substring(3)));
    d = z.startsWith('-') ? d.add(desfase) : d.subtract(desfase);
  }
  return d.toLocal();
}

// Las fuentes marcadas con #sucesos son generales: se quedan solo los titulares de sucesos
final _sucesos = RegExp(r'\b(detenid|muert[oa]|fallec|accidente|incendi|apuñal|asesin|homicid|agresi[oó]n|atropell|tiroteo|desaparec|herid[oa]|robos?(?![a-záéíóúñ])|estafa|guardia civil|polic[ií]a|mossos|ertzaintza|narco|explosi[oó]n|derrumbe)', caseSensitive: false);

Future<List<Noticia>> _leerFuente(String url) async {
  try {
    final r = await http.get(Uri.parse(url), headers: {'User-Agent': 'Mozilla/5.0 MessengerCasa'}).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return [];
    final cabecera = latin1.decode(r.bodyBytes.take(200).toList()).toLowerCase();
    final texto = cabecera.contains('iso-8859') ? latin1.decode(r.bodyBytes) : utf8.decode(r.bodyBytes, allowMalformed: true);
    final doc = XmlDocument.parse(texto);
    final host = Uri.parse(url).host;
    final fuente = host.contains('elpais')
        ? 'El País'
        : host.contains('elmundo')
            ? 'El Mundo'
            : host.contains('20minutos')
                ? '20minutos'
                : host.contains('xataka')
                    ? 'Xataka'
                    : host.contains('genbeta')
                        ? 'Genbeta'
                        : 'Google Noticias';
    final lista = <Noticia>[];
    for (final e in [...doc.findAllElements('item'), ...doc.findAllElements('entry')]) {
      if (lista.length == 25) break;
      final titulo = (e.getElement('title')?.innerText ?? '').replaceAll(RegExp(r'<[^>]*>'), '').trim();
      final l = e.getElement('link');
      final enlace = (l?.getAttribute('href') ?? l?.innerText ?? '').trim();
      if (titulo.isEmpty || !enlace.startsWith('http')) continue;
      if (url.endsWith('#sucesos') && !_sucesos.hasMatch(titulo)) continue;
      final f = e.getElement('pubDate') ?? e.getElement('published') ?? e.getElement('updated');
      lista.add(Noticia(titulo, enlace, fuente, f == null ? null : _fecha(f.innerText)));
    }
    return lista;
  } catch (_) {
    return []; // una web caída no impide ver las demás
  }
}

Future<List<Noticia>> _leer(List<String> urls) async {
  final todas = (await Future.wait(urls.map(_leerFuente))).expand((x) => x).toList();
  final vistas = <String>{};
  todas.retainWhere((n) => vistas.add(n.titulo.toLowerCase()));
  final antigua = DateTime(2000);
  todas.sort((a, b) => (b.fecha ?? antigua).compareTo(a.fecha ?? antigua));
  return todas;
}

class Noticias extends StatefulWidget {
  const Noticias({super.key});
  @override
  State<Noticias> createState() => _Noticias();
}

class _Noticias extends State<Noticias> {
  Set<String>? elegidas;

  @override
  void initState() {
    super.initState();
    leerElegidas().then((e) {
      if (mounted) setState(() => elegidas = e);
    });
  }

  Future<void> elegir() async {
    final marcadas = {...?elegidas};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, poner) => AlertDialog(
          title: const Text('¿Qué noticias quieres?'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              const Text('Verás estas categorías y recibirás sus avisos.'),
              for (final e in categorias.entries)
                CheckboxListTile(
                  dense: true,
                  title: Text(e.value.$1),
                  value: marcadas.contains(e.key),
                  onChanged: (v) => poner(() => v == true ? marcadas.add(e.key) : marcadas.remove(e.key)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('noticias', marcadas.join(','));
    if (mounted) setState(() => elegidas = marcadas);
    unawaited(sincronizarNoticias());
  }

  @override
  Widget build(BuildContext context) {
    final e = elegidas;
    if (e == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pestanas = <(String, List<String>)>[
      ('Portada', _portada),
      for (final c in categorias.entries)
        if (e.contains(c.key)) c.value,
    ];
    return DefaultTabController(
      key: ValueKey(pestanas.map((p) => p.$1).join()),
      length: pestanas.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Noticias'),
          actions: [IconButton(onPressed: elegir, tooltip: 'Elegir categorías', icon: const Icon(Icons.tune))],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final p in pestanas) Tab(text: p.$1)]),
        ),
        body: Column(children: [
          if (e.isEmpty)
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Elige tus categorías'),
              trailing: const Icon(Icons.chevron_right),
              onTap: elegir,
            ),
          Expanded(child: TabBarView(children: [for (final p in pestanas) _Lista(p.$2, key: ValueKey(p.$1))])),
        ]),
      ),
    );
  }
}

class _Lista extends StatefulWidget {
  final List<String> urls;
  const _Lista(this.urls, {super.key});
  @override
  State<_Lista> createState() => _ListaEstado();
}

class _ListaEstado extends State<_Lista> with AutomaticKeepAliveClientMixin {
  late Future<List<Noticia>> carga = _leer(widget.urls);

  @override
  bool get wantKeepAlive => true;

  Future<void> recargar() async {
    final nueva = _leer(widget.urls);
    setState(() => carga = nueva);
    await nueva;
  }

  String cuando(DateTime? f) {
    if (f == null) return '';
    String d(int n) => '$n'.padLeft(2, '0');
    return ' · ${d(f.day)}/${d(f.month)} ${d(f.hour)}:${d(f.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<List<Noticia>>(
      future: carga,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final l = s.data ?? [];
        return RefreshIndicator(
          onRefresh: recargar,
          child: l.isEmpty
              ? ListView(children: const [
                  Padding(padding: EdgeInsets.all(32), child: Text('No se pudieron cargar las noticias. Comprueba la conexión y desliza hacia abajo.', textAlign: TextAlign.center)),
                ])
              : ListView.separated(
                  itemCount: l.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) => ListTile(
                    title: Text(l[i].titulo),
                    subtitle: Text('${l[i].fuente}${cuando(l[i].fecha)}'),
                    onTap: () => launchUrl(Uri.parse(l[i].enlace), mode: LaunchMode.externalApplication),
                  ),
                ),
        );
      },
    );
  }
}
