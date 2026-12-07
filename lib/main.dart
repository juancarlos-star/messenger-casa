import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const host = 'msn.jctecnologia.xyz';
const azul = Color(0xFF1F5FA8);
const celeste = Color(0xFFD6E9FB);
const estados = {'available': 'Disponible', 'busy': 'Ocupado', 'away': 'Ausente', 'invisible': 'Invisible'};
const colores = {'available': Colors.green, 'busy': Colors.red, 'away': Colors.orange};

String token = '', yo = '', miNombre = '';
final eventos = StreamController<Map<String, dynamic>>.broadcast();
WebSocketChannel? canal;
Timer? reintento;

Future<dynamic> api(String metodo, String ruta, [Map? cuerpo]) async {
  final req = http.Request(metodo, Uri.parse('https://$host/api/$ruta'));
  req.headers['Content-Type'] = 'application/json';
  if (token.isNotEmpty) req.headers['Authorization'] = 'Bearer $token';
  if (cuerpo != null) req.body = jsonEncode(cuerpo);
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 25)));
  final datos = jsonDecode(utf8.decode(res.bodyBytes));
  if (res.statusCode >= 300) throw datos['error'] ?? 'Error ${res.statusCode}';
  return datos;
}

void conectar() {
  reintento?.cancel();
  if (token.isEmpty) return;
  final c = WebSocketChannel.connect(Uri.parse('wss://$host/ws?token=$token'));
  canal = c;
  c.ready.catchError((_) {});
  void caido() {
    if (canal != c || token.isEmpty) return;
    reintento?.cancel();
    reintento = Timer(const Duration(seconds: 5), conectar);
  }
  c.stream.listen((d) => eventos.add(jsonDecode(d as String)), onDone: caido, onError: (_) => caido());
}

void aviso(BuildContext c, Object e) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));

String tam(num b) => b < 1048576 ? '${(b / 1024).ceil()} KB' : '${(b / 1048576).toStringAsFixed(1)} MB';

Future<void> subir(String contacto, String ruta, String nombre) async {
  final tipo = lookupMimeType(nombre) ?? 'application/octet-stream';
  final req = http.MultipartRequest('POST', Uri.parse('https://$host/api/messages/$contacto'));
  req.headers['Authorization'] = 'Bearer $token';
  req.files.add(await http.MultipartFile.fromPath('file', ruta, filename: nombre, contentType: MediaType.parse(tipo)));
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 10)));
  if (res.statusCode >= 300) {
    String m = 'Error ${res.statusCode}';
    try {
      m = jsonDecode(utf8.decode(res.bodyBytes))['error'] ?? m;
    } catch (_) {}
    throw m;
  }
}

Future<String> bajar(Map f) async {
  final dir = Directory('${Directory.systemTemp.path}/msn');
  await dir.create(recursive: true);
  final id = (f['url'] as String).split('/').last;
  final nombre = (f['name'] as String).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final destino = File('${dir.path}/${id}_$nombre');
  if (await destino.exists() && await destino.length() == f['size']) return destino.path;
  final cli = http.Client();
  try {
    final req = http.Request('GET', Uri.parse('https://$host${f['url']}'));
    req.headers['Authorization'] = 'Bearer $token';
    final res = await cli.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw 'No se pudo descargar el archivo.';
    final temporal = File('${destino.path}.part');
    await res.stream.pipe(temporal.openWrite());
    await temporal.rename(destino.path);
  } finally {
    cli.close();
  }
  return destino.path;
}

PreferredSizeWidget barra(String titulo, String sub, [List<Widget>? acciones]) => AppBar(
      foregroundColor: Colors.white,
      actions: acciones,
      flexibleSpace: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF5BA3E0), azul]))),
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(fontSize: 18)),
        if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 12)),
      ]),
    );

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  token = p.getString('token') ?? '';
  yo = p.getString('yo') ?? '';
  miNombre = p.getString('nombre') ?? '';
  conectar();
  runApp(MaterialApp(
    title: 'Messenger Casa',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: azul, scaffoldBackgroundColor: Colors.white),
    home: token.isEmpty ? const Entrar() : const Contactos(),
  ));
}

class Entrar extends StatefulWidget {
  const Entrar({super.key});
  @override
  State<Entrar> createState() => _Entrar();
}

class _Entrar extends State<Entrar> {
  final usuario = TextEditingController(), clave = TextEditingController();
  bool ocupado = false;

  Future<void> entrar() async {
    setState(() => ocupado = true);
    try {
      final r = await api('POST', 'login', {'username': usuario.text.trim(), 'password': clave.text});
      token = r['token'];
      yo = r['user']['username'];
      miNombre = r['user']['display_name'];
      final p = await SharedPreferences.getInstance();
      await p.setString('token', token);
      await p.setString('yo', yo);
      await p.setString('nombre', miNombre);
      conectar();
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Contactos()));
    } catch (e) {
      if (mounted) {
        aviso(context, e);
        setState(() => ocupado = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: celeste,
        appBar: barra('Messenger Casa', ''),
        body: ListView(padding: const EdgeInsets.all(32), children: [
          const Icon(Icons.people, size: 90, color: azul),
          TextField(controller: usuario, autocorrect: false, decoration: const InputDecoration(labelText: 'Usuario')),
          TextField(controller: clave, obscureText: true, decoration: const InputDecoration(labelText: 'Contraseña')),
          const SizedBox(height: 24),
          FilledButton(onPressed: ocupado ? null : entrar, child: Text(ocupado ? 'Conectando...' : 'Iniciar sesión')),
        ]),
      );
}

class Contactos extends StatefulWidget {
  const Contactos({super.key});
  @override
  State<Contactos> createState() => _Contactos();
}

class _Contactos extends State<Contactos> {
  List lista = [];
  String miEstado = 'available';
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (e['type'] != 'typing') cargar();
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
      final me = await api('GET', 'me');
      final r = await api('GET', 'contacts');
      if (mounted) setState(() { lista = r; miEstado = me['status']; });
    } catch (e) {
      if (e == 'No autorizado.') {
        salir();
      } else if (mounted) {
        aviso(context, e);
      }
    }
  }

  Future<void> salir() async {
    if (token.isEmpty) return;
    token = '';
    reintento?.cancel();
    canal?.sink.close();
    (await SharedPreferences.getInstance()).clear();
    if (mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const Entrar()), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barra(miNombre, estados[miEstado] ?? '', [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'salir') return salir();
              try {
                await api('PUT', 'me', {'status': v});
                cargar();
              } catch (e) {
                if (context.mounted) aviso(context, e);
              }
            },
            itemBuilder: (_) => [
              for (final s in estados.entries) PopupMenuItem(value: s.key, child: Text(s.value)),
              const PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          )
        ]),
        body: RefreshIndicator(
          onRefresh: cargar,
          child: ListView(children: [
            for (final c in lista)
              ListTile(
                leading: Icon(Icons.person, size: 40, color: colores[c['status']] ?? Colors.grey),
                title: Text('${c['display_name']} (${estados[c['status']] ?? 'Desconectado'})'),
                trailing: c['unread'] > 0 ? Badge(label: Text('${c['unread']}')) : null,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
                  cargar();
                },
              ),
          ]),
        ),
      );
}

class Chat extends StatefulWidget {
  final Map contacto;
  const Chat(this.contacto, {super.key});
  @override
  State<Chat> createState() => _Chat();
}

class _Chat extends State<Chat> {
  final texto = TextEditingController();
  List mensajes = [];
  bool escribiendo = false, enviando = false, subiendo = false;
  Timer? apagar;
  DateTime ultimoAviso = DateTime(2000);
  StreamSubscription? sub;
  String get otro => widget.contacto['username'];

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (e['type'] == 'typing' && e['from'] == otro) {
        setState(() => escribiendo = true);
        apagar?.cancel();
        apagar = Timer(const Duration(seconds: 3), () => setState(() => escribiendo = false));
      } else if (e['type'] == 'hello' || e['type'] == 'read' || (e['type'] == 'message' && e['message']['from'] == otro)) {
        cargar();
      }
    });
    cargar();
  }

  @override
  void dispose() {
    sub?.cancel();
    apagar?.cancel();
    super.dispose();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'messages/$otro?limit=200');
      if (!mounted) return;
      setState(() => mensajes = r);
      await api('POST', 'messages/$otro/read');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> enviar() async {
    final t = texto.text.trim();
    if (t.isEmpty || enviando) return;
    enviando = true;
    try {
      await api('POST', 'messages/$otro', {'text': t});
      texto.clear();
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    enviando = false;
  }

  Future<void> adjuntar(FileType tipo) async {
    try {
      final r = await FilePicker.platform.pickFiles(type: tipo);
      final f = r?.files.single;
      if (f == null || f.path == null) return;
      if (f.size > 100 * 1024 * 1024) {
        if (mounted) aviso(context, 'El archivo supera los 100 MB.');
        return;
      }
      setState(() => subiendo = true);
      await subir(otro, f.path!, f.name);
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => subiendo = false);
  }

  void menuAdjuntar() => showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
          child: Wrap(children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Fotos y vídeos'),
              onTap: () {
                Navigator.pop(ctx);
                adjuntar(FileType.media);
              },
            ),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('Documento o archivo'),
              onTap: () {
                Navigator.pop(ctx);
                adjuntar(FileType.any);
              },
            ),
          ]),
        ),
      );

  Future<void> abrirArchivo(Map f) async {
    aviso(context, 'Abriendo ${f['name']}...');
    try {
      final ruta = await bajar(f);
      final r = await OpenFilex.open(ruta);
      if (mounted && r.type != ResultType.done) aviso(context, 'No hay ninguna app para abrir este archivo.');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Widget imagen(Map f) => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Visor(f))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            'https://$host${f['url']}',
            headers: {'Authorization': 'Bearer $token'},
            width: 220,
            cacheWidth: 660,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 48),
            loadingBuilder: (c, w, p) =>
                p == null ? w : const SizedBox(width: 220, height: 140, child: Center(child: CircularProgressIndicator())),
          ),
        ),
      );

  Widget cuerpo(Map m, bool mio) {
    final color = mio ? Colors.black : azul;
    final f = m['file'];
    if (f == null) {
      return SelectableText(m['text'] ?? '', style: TextStyle(fontSize: 16, color: color));
    }
    if (m['type'] == 'image') return imagen(f);
    final audio = m['type'] == 'audio';
    final icono = m['type'] == 'video' ? Icons.videocam : (audio ? Icons.mic : Icons.insert_drive_file);
    return InkWell(
      onTap: () => abrirArchivo(f),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: celeste, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, color: azul),
          const SizedBox(width: 8),
          Flexible(child: Text('${audio ? 'Nota de voz' : f['name']} · ${tam(f['size'])}', style: TextStyle(color: color))),
        ]),
      ),
    );
  }

  Widget linea(Map m) {
    final mio = m['from'] == yo;
    final h = DateTime.fromMillisecondsSinceEpoch(m['created_at']);
    final hora = '${h.day}/${h.month} ${h.hour}:${h.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${mio ? miNombre : widget.contacto['display_name']} dice:  ($hora)${mio && m['read_at'] != null ? '  ✓ leído' : ''}',
            style: const TextStyle(color: Colors.grey, fontSize: 12)),
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: cuerpo(m, mio),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barra(widget.contacto['display_name'], escribiendo ? 'está escribiendo un mensaje...' : widget.contacto['status_text']),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                itemCount: mensajes.length,
                itemBuilder: (_, i) => linea(mensajes[mensajes.length - 1 - i]),
              ),
            ),
            if (subiendo) const LinearProgressIndicator(),
            Container(
              color: celeste,
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.attach_file, color: azul), onPressed: subiendo ? null : menuAdjuntar),
                Expanded(
                  child: TextField(
                    controller: texto,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: 'Escribe un mensaje'),
                    onChanged: (_) {
                      if (DateTime.now().difference(ultimoAviso).inSeconds < 2) return;
                      ultimoAviso = DateTime.now();
                      canal?.sink.add(jsonEncode({'type': 'typing', 'to': otro}));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: enviar, child: const Text('Enviar')),
              ]),
            ),
          ]),
        ),
      );
}

class Visor extends StatelessWidget {
  final Map f;
  const Visor(this.f, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text('${f['name']}', style: const TextStyle(fontSize: 14)),
        ),
        body: InteractiveViewer(
          maxScale: 6,
          child: Image.network(
            'https://$host${f['url']}',
            headers: {'Authorization': 'Bearer $token'},
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white, size: 64),
          ),
        ),
      );
}
