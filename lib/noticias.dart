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
  final String resumen, imagen;
  Noticia(this.titulo, this.enlace, this.fuente, this.fecha, [this.resumen = '', this.imagen = '']);

  Map<String, dynamic> toJson() => {'t': titulo, 'e': enlace, 'f': fuente, 'd': fecha?.toIso8601String(), 'r': resumen, 'i': imagen};
  static Noticia deJson(dynamic j) => Noticia('${j['t']}', '${j['e']}', '${j['f']}', DateTime.tryParse('${j['d']}'), '${j['r'] ?? ''}', '${j['i'] ?? ''}');
}

const _entidades = {
  'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': ' ', 'laquo': '«', 'raquo': '»', 'hellip': '…',
  'aacute': 'á', 'eacute': 'é', 'iacute': 'í', 'oacute': 'ó', 'uacute': 'ú', 'ntilde': 'ñ', 'iquest': '¿', 'iexcl': '¡',
};

// Quita etiquetas HTML y traduce los símbolos escritos como &...;
String _limpiar(String t) => t
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAllMapped(RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'), (m) {
      final e = m[1]!;
      if (!e.startsWith('#')) return _entidades[e] ?? m[0]!;
      final n = e.startsWith('#x') || e.startsWith('#X') ? int.tryParse(e.substring(2), radix: 16) : int.tryParse(e.substring(1));
      return n == null || n > 0x10FFFF ? m[0]! : String.fromCharCode(n);
    })
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

// La foto puede venir en varios sitios según la web
String _foto(XmlElement e) {
  var url = '';
  for (final x in e.descendants.whereType<XmlElement>()) {
    final n = x.name.qualified;
    final u = x.getAttribute('url') ?? '';
    final tipo = '${x.getAttribute('type') ?? ''} ${x.getAttribute('medium') ?? ''}';
    final esFoto = n == 'media:thumbnail' || ((n == 'media:content' || n == 'enclosure') && !tipo.contains('video') && !tipo.contains('audio'));
    if (esFoto && u.isNotEmpty) {
      url = u;
      break;
    }
  }
  if (url.isEmpty) {
    final texto = e.children.whereType<XmlElement>().map((x) => x.innerText).join(' ');
    url = RegExp(r"""<img[^>]+src=["']([^"']+)["']""").firstMatch(texto)?[1] ?? '';
  }
  url = url.replaceAll('&amp;', '&').replaceFirst(RegExp(r'^http://'), 'https://');
  return url.startsWith('https://') ? url : '';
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
      final titulo = _limpiar(e.getElement('title')?.innerText ?? '');
      final l = e.getElement('link');
      final enlace = (l?.getAttribute('href') ?? l?.innerText ?? '').trim();
      if (titulo.isEmpty || !enlace.startsWith('http')) continue;
      if (url.endsWith('#sucesos') && !_sucesos.hasMatch(titulo)) continue;
      final f = e.getElement('pubDate') ?? e.getElement('published') ?? e.getElement('updated');
      var resumen = _limpiar((e.getElement('description') ?? e.getElement('summary') ?? e.getElement('content'))?.innerText ?? '');
      if (resumen.length > 220) resumen = resumen.substring(0, 220);
      lista.add(Noticia(titulo, enlace, fuente, f == null ? null : _fecha(f.innerText), resumen, _foto(e)));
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

// ---------- Aspecto ----------
const _azulTexto = Color(0xFF0A3D9C);
const _azulVivo = Color(0xFF0B63D6);
const _borde = Color(0xFFA9CFF0);

const _iconos = {
  'cultura': '🎬', 'tecnologia': '💻', 'informatica': '🌍', 'salud': '❤️',
  'economia': '🪙', 'sucesos': '🏆', 'deportes': '⚽', 'hogar': '🏠',
};

BoxDecoration _caja({double radio = 10, List<Color> colores = const [Color(0xFFFFFFFF), Color(0xFFE4F2FD)], Color borde = _borde}) => BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colores),
      borderRadius: BorderRadius.circular(radio),
      border: Border.all(color: borde),
      boxShadow: const [BoxShadow(color: Color(0x22004A8F), blurRadius: 3, offset: Offset(0, 1))],
    );

// Cintas verde y blanca de la cabecera
class _Cintas extends CustomPainter {
  @override
  void paint(Canvas c, Size t) {
    final w = t.width, h = t.height;
    final verde = Path()
      ..moveTo(w * .42, h)
      ..quadraticBezierTo(w * .72, h * .25, w, h * .18)
      ..lineTo(w, h * .62)
      ..quadraticBezierTo(w * .75, h * .62, w * .55, h)
      ..close();
    c.drawPath(verde, Paint()..color = const Color(0x6690E06A));
    final blanca = Path()
      ..moveTo(w * .2, h)
      ..quadraticBezierTo(w * .65, h * .35, w, h * .45)
      ..lineTo(w, h * .75)
      ..quadraticBezierTo(w * .65, h * .65, w * .38, h)
      ..close();
    c.drawPath(blanca, Paint()..color = const Color(0x66FFFFFF));
  }

  @override
  bool shouldRepaint(covariant CustomPainter viejo) => false;
}

// ---------- Ventana para elegir categorías ----------
class _Selector extends StatefulWidget {
  final Set<String> inicial;
  const _Selector(this.inicial);
  @override
  State<_Selector> createState() => _SelectorEstado();
}

class _SelectorEstado extends State<_Selector> {
  late final marcadas = {...widget.inicial};

  void cambiar(String id) => setState(() {
        if (!marcadas.remove(id)) marcadas.add(id);
      });

  Widget boton(String icono, String texto, bool principal, VoidCallback f) => Expanded(
        child: InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 46,
            decoration: _caja(
              colores: principal ? const [Color(0xFF2E9BFF), Color(0xFF0A5BD3)] : const [Color(0xFFFFFFFF), Color(0xFFC9E6FB)],
              borde: const Color(0xFF2C84D6),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(icono, style: const TextStyle(fontSize: 19)),
              const SizedBox(width: 8),
              Text(texto, style: TextStyle(fontSize: 16, color: principal ? Colors.white : _azulTexto, fontWeight: principal ? FontWeight.bold : FontWeight.w500)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 40),
        backgroundColor: Colors.transparent,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: _caja(radio: 18, colores: const [Color(0xFFF7FCFF), Color(0xFFE3F2FE)], borde: const Color(0xFF3C9BE0)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD4ECFF), Color(0xFFAFDBFA)])),
              child: Row(children: [
                Image.asset('assets/imagenes/ic_noticias.png', width: 44, height: 44),
                const SizedBox(width: 10),
                const Expanded(child: Text('¿Qué noticias quieres?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _azulTexto))),
                InkWell(
                  onTap: () => Navigator.pop(context),
                  child: Container(width: 34, height: 34, decoration: _caja(radio: 8), child: const Icon(Icons.close, color: _azulTexto)),
                ),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Text('Verás estas categorías y recibirás sus avisos.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: _azulTexto)),
            ),
            const Divider(height: 1, thickness: 1.5, color: Color(0xFF7DBBEA), indent: 12, endIndent: 12),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 18), children: [
                for (final e in categorias.entries)
                  InkWell(
                    onTap: () => cambiar(e.key),
                    child: Container(
                      height: 42,
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFBFDDF5)))),
                      child: Row(children: [
                        const SizedBox(width: 10),
                        SizedBox(width: 36, child: Text(_iconos[e.key] ?? '', style: const TextStyle(fontSize: 24))),
                        const SizedBox(width: 14),
                        Expanded(child: Text(e.value.$1, style: const TextStyle(fontSize: 16, color: _azulTexto))),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: marcadas.contains(e.key) ? _azulVivo : Colors.white,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _azulVivo, width: 1.6),
                          ),
                          child: marcadas.contains(e.key) ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
                        ),
                        const SizedBox(width: 6),
                      ]),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(30, 14, 22, 14),
              child: Row(children: [
                boton('🚫', 'Cancelar', false, () => Navigator.pop(context)),
                const SizedBox(width: 22),
                boton('💾', 'Guardar', true, () => Navigator.pop(context, marcadas)),
              ]),
            ),
          ]),
        ),
      );
}

// ---------- Pantalla de noticias ----------
class Noticias extends StatefulWidget {
  const Noticias({super.key});
  @override
  State<Noticias> createState() => _Noticias();
}

class _Noticias extends State<Noticias> {
  Set<String> elegidas = {};
  List<Noticia> favoritas = [];
  String vista = 'portada'; // portada, favoritos o el id de una categoría
  late Future<List<Noticia>> carga = _leer(_portada);

  @override
  void initState() {
    super.initState();
    cargarAjustes();
  }

  Future<void> cargarAjustes() async {
    final e = await leerElegidas();
    final p = await SharedPreferences.getInstance();
    var f = <Noticia>[];
    try {
      f = (jsonDecode(p.getString('noticias_fav') ?? '[]') as List).map(Noticia.deJson).toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      elegidas = e;
      favoritas = f;
    });
  }

  void ver(String v) {
    setState(() {
      vista = v;
      if (v != 'favoritos') carga = _leer(v == 'portada' ? _portada : categorias[v]!.$2);
    });
  }

  Future<void> recargar() async {
    if (vista == 'favoritos') return;
    ver(vista);
    await carga;
  }

  Future<void> elegir() async {
    final nuevas = await showDialog<Set<String>>(context: context, builder: (_) => _Selector(elegidas));
    if (nuevas == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('noticias', nuevas.join(','));
    if (!mounted) return;
    setState(() => elegidas = nuevas);
    if (categorias.containsKey(vista) && !nuevas.contains(vista)) ver('portada');
    unawaited(sincronizarNoticias());
  }

  // Mantener pulsada una noticia la guarda o la quita de Favoritos
  Future<void> favorita(Noticia n) async {
    final estaba = favoritas.any((x) => x.enlace == n.enlace);
    setState(() {
      favoritas = estaba ? favoritas.where((x) => x.enlace != n.enlace).toList() : [n, ...favoritas];
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(estaba ? 'Quitada de Favoritos' : 'Guardada en Favoritos'), duration: const Duration(seconds: 2)));
    final p = await SharedPreferences.getInstance();
    await p.setString('noticias_fav', jsonEncode(favoritas.map((x) => x.toJson()).toList()));
  }

  Widget cabecera() => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3FA9F5), Color(0xFFBFE6FF), Color(0xFFDDF4FF)])),
        child: CustomPaint(
          painter: _Cintas(),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(children: [
                InkWell(onTap: () => Navigator.pop(context), child: Image.asset('assets/imagenes/ic_noticias.png', width: 58, height: 52)),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Noticias', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _azulTexto)),
                    Text('Mantente informado', style: TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: _azulVivo)),
                  ]),
                ),
                InkWell(
                  onTap: recargar,
                  child: Container(width: 40, height: 40, decoration: _caja(), child: const Icon(Icons.refresh, color: _azulVivo, size: 28)),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget pestana(IconData icono, String texto, bool activa, {bool flecha = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: activa ? _azulVivo : Colors.transparent))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 19, color: _azulVivo),
          const SizedBox(width: 8),
          Flexible(child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: _azulTexto))),
          if (flecha) const Icon(Icons.keyboard_arrow_down, size: 20, color: _azulVivo),
        ]),
      );

  Widget pestanas() => Container(
        margin: const EdgeInsets.fromLTRB(7, 4, 7, 2),
        decoration: _caja(),
        child: Row(children: [
          InkWell(onTap: () => ver('portada'), child: pestana(Icons.home, 'Portada', vista == 'portada')),
          Container(width: 1, height: 28, color: _borde),
          Flexible(
            child: PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'elegir') {
                  elegir();
                } else {
                  ver(v);
                }
              },
              itemBuilder: (_) => [
                for (final e in categorias.entries)
                  if (elegidas.contains(e.key)) PopupMenuItem(value: e.key, child: Text('${_iconos[e.key]}  ${e.value.$1}')),
                const PopupMenuItem(value: 'elegir', child: Text('⚙️  Elegir categorías')),
              ],
              child: pestana(Icons.notifications, categorias[vista]?.$1 ?? 'Mis categorías', categorias.containsKey(vista), flecha: true),
            ),
          ),
        ]),
      );

  String cuando(DateTime? f) {
    if (f == null) return '';
    String d(int n) => '$n'.padLeft(2, '0');
    return ' • ${d(f.day)}/${d(f.month)} ${d(f.hour)}:${d(f.minute)}';
  }

  Widget sinFoto() => Container(color: const Color(0xFFD5EAFB), child: const Icon(Icons.article, color: _azulVivo, size: 34));

  Widget tarjeta(Noticia n) => Container(
        margin: const EdgeInsets.fromLTRB(7, 3, 7, 3),
        decoration: _caja(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => launchUrl(Uri.parse(n.enlace), mode: LaunchMode.externalApplication),
            onLongPress: () => favorita(n),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 4, 7),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 92,
                    height: 66,
                    child: n.imagen.isEmpty ? sinFoto() : Image.network(n.imagen, fit: BoxFit.cover, cacheWidth: 320, errorBuilder: (_, __, ___) => sinFoto()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n.titulo, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.15, fontWeight: FontWeight.bold, color: _azulTexto)),
                    if (n.resumen.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(n.resumen, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, height: 1.2, color: Color(0xFF22344F))),
                    ],
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.public, size: 13, color: _azulVivo),
                      const SizedBox(width: 5),
                      Flexible(child: Text('${n.fuente}${cuando(n.fecha)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF34507A)))),
                    ]),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: _azulVivo, size: 28),
              ]),
            ),
          ),
        ),
      );

  Widget vacio(String texto) => ListView(children: [
        Padding(padding: const EdgeInsets.all(32), child: Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: _azulTexto))),
      ]);

  Widget lista(List<Noticia> l) => ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        itemCount: l.length,
        itemBuilder: (_, i) => tarjeta(l[i]),
      );

  Widget contenido() {
    if (vista == 'favoritos') {
      return favoritas.isEmpty ? vacio('Mantén pulsada una noticia para guardarla aquí.') : lista(favoritas);
    }
    return FutureBuilder<List<Noticia>>(
      future: carga,
      builder: (_, s) {
        if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final l = s.data ?? [];
        return RefreshIndicator(
          onRefresh: recargar,
          child: l.isEmpty ? vacio('No se pudieron cargar las noticias. Comprueba la conexión y desliza hacia abajo.') : lista(l),
        );
      },
    );
  }

  Widget abajo(Widget icono, String texto, bool activo, VoidCallback f) => Expanded(
        child: InkWell(
          onTap: f,
          child: Container(
            margin: const EdgeInsets.all(3),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: activo ? _caja(colores: const [Color(0xFFF4FBFF), Color(0xFFBFE0FA)]) : null,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              icono,
              Text(texto, maxLines: 1, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _azulTexto)),
            ]),
          ),
        ),
      );

  Widget barraAbajo() => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD9EEFF), Color(0xFF9FD0F7)])),
        child: SafeArea(
          top: false,
          child: Row(children: [
            abajo(const Icon(Icons.home, color: _azulVivo, size: 28), 'Inicio', vista == 'portada', () => ver('portada')),
            abajo(const Icon(Icons.folder, color: _azulVivo, size: 28), 'Categorías', categorias.containsKey(vista), elegir),
            abajo(const Icon(Icons.star, color: Color(0xFFF5B400), size: 28), 'Favoritos', vista == 'favoritos', () => ver('favoritos')),
            abajo(
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                onSelected: (v) {
                  if (v == 'elegir') elegir();
                  if (v == 'recargar') recargar();
                  if (v == 'salir') Navigator.pop(context);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'elegir', child: Text('Elegir categorías')),
                  PopupMenuItem(value: 'recargar', child: Text('Actualizar')),
                  PopupMenuItem(value: 'salir', child: Text('Volver a contactos')),
                ],
                child: const SizedBox(height: 28, width: 60, child: Icon(Icons.more_horiz, color: _azulVivo, size: 30)),
              ),
              'Más',
              false,
              () {},
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFCFE8FB),
        body: Column(children: [
          cabecera(),
          pestanas(),
          Expanded(child: contenido()),
          barraAbajo(),
        ]),
      );
}
