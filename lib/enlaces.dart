import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// Vista previa de enlaces: título, descripción y foto de la página, como en WhatsApp.
// La descarga el propio móvil (no el servidor) y se guarda en memoria mientras la app está abierta.

final _reEnlace = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);
final _cache = <String, Map<String, String>?>{};
final _vuelos = <String, Future<Map<String, String>?>>{};

bool _publico(String host) {
  final h = host.toLowerCase();
  if (h == 'localhost' || h.endsWith('.local') || h.endsWith('.lan') || h.endsWith('.internal')) return false;
  if (RegExp(r'^[\d.]+$').hasMatch(h) || h.contains(':')) return false; // direcciones IP (también las de tu red)
  return h.contains('.');
}

// Primer enlace de un texto, sin signos de puntuación pegados al final
String? primerEnlace(String t) {
  final m = _reEnlace.firstMatch(t);
  if (m == null) return null;
  var u = m.group(0)!;
  while (u.isNotEmpty && '.,;:!?)]}\'"'.contains(u[u.length - 1])) {
    u = u.substring(0, u.length - 1);
  }
  final uri = Uri.tryParse(u);
  if (uri == null || uri.host.isEmpty || !_publico(uri.host)) return null;
  return u;
}

String _limpia(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&#x27;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? _meta(String html, String clave) {
  final a = RegExp(r'''<meta[^>]+(?:property|name)=["']KEY["'][^>]*?content=(["'])(.*?)\1'''.replaceFirst('KEY', clave), caseSensitive: false).firstMatch(html);
  if (a != null) return a.group(2);
  final b = RegExp(r'''<meta[^>]+content=(["'])(.*?)\1[^>]*?(?:property|name)=["']KEY["']'''.replaceFirst('KEY', clave), caseSensitive: false).firstMatch(html);
  return b?.group(2);
}

Future<Map<String, String>?> _descargar(String url) async {
  try {
    final r = await http.get(Uri.parse(url), headers: {
      'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (compatible; MessengerCasa/1.0)',
      'Accept': 'text/html',
      'Accept-Language': 'es-ES,es;q=0.9',
    }).timeout(const Duration(seconds: 7));
    if (r.statusCode != 200 || !(r.headers['content-type'] ?? '').contains('html')) return null;
    final bytes = r.bodyBytes.length > 300000 ? r.bodyBytes.sublist(0, 300000) : r.bodyBytes;
    final html = utf8.decode(bytes, allowMalformed: true);
    var titulo = _meta(html, 'og:title') ?? _meta(html, 'twitter:title');
    titulo ??= RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(html)?.group(1);
    final desc = _meta(html, 'og:description') ?? _meta(html, 'description') ?? _meta(html, 'twitter:description');
    var foto = _meta(html, 'og:image') ?? _meta(html, 'twitter:image');
    if (foto != null && foto.isNotEmpty) {
      foto = Uri.parse(url).resolve(_limpia(foto)).toString();
      if (!foto.startsWith('http')) foto = null;
    }
    final t = _limpia(titulo ?? '');
    if (t.isEmpty) return null;
    return {'titulo': t, 'desc': _limpia(desc ?? ''), 'foto': foto ?? '', 'sitio': Uri.parse(url).host.replaceFirst('www.', '')};
  } catch (_) {
    return null;
  }
}

Future<Map<String, String>?> _vista(String url) {
  if (_cache.containsKey(url)) return Future.value(_cache[url]);
  return _vuelos.putIfAbsent(url, () async {
    final d = await _descargar(url);
    _cache[url] = d;
    _vuelos.remove(url);
    return d;
  });
}

class PrevEnlace extends StatefulWidget {
  final String url;
  const PrevEnlace(this.url, {super.key});
  @override
  State<PrevEnlace> createState() => _PrevEnlace();
}

class _PrevEnlace extends State<PrevEnlace> {
  Map<String, String>? datos;

  @override
  void initState() {
    super.initState();
    _vista(widget.url).then((d) {
      if (mounted) setState(() => datos = d);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = datos;
    if (d == null) return const SizedBox.shrink(); // mientras carga, o si la página no tiene vista previa, no se muestra nada
    return InkWell(
      onTap: () => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication),
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFF9FC3E4)),
          borderRadius: BorderRadius.circular(6),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (d['foto']!.isNotEmpty)
            Image.network(d['foto']!, height: 140, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d['sitio']!, style: const TextStyle(fontSize: 11, color: Colors.black45)),
              Text(d['titulo']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1B3F6B))),
              if (d['desc']!.isNotEmpty) Text(d['desc']!, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ]),
          ),
        ]),
      ),
    );
  }
}
