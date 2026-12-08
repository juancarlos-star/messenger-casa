import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'llamada.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const host = 'msn.jctecnologia.xyz';
const azul = Color(0xFF1F5FA8);
const azulOscuro = Color(0xFF1B3F6B);
const celeste = Color(0xFFD6E9FB);
const borde = Color(0xFF9FC3E4);
const maxMb = 100;
const estados = {'available': 'Disponible', 'busy': 'Ocupado', 'away': 'Ausente', 'invisible': 'Invisible'};
const fondoAero = BoxDecoration(
    gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFBFDDF6), Color(0xFFE6F2FC), Colors.white],
        stops: [0, .35, 1]));
const emojisLista = ['😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣', '😊', '😇', '🙂', '😉', '😍', '😘', '😋', '😜', '🤗', '🤔', '😎', '😢', '😭', '😡', '😴', '🥳', '😱', '🙄', '👍', '👎', '👋', '🙏', '👏', '💪', '❤️', '💔', '🎉', '🎂', '🎁', '🌹', '☀️', '⭐'];

String token = '', yo = '', miNombre = '', miEstado = 'available';
int miAvatar = 0;
final eventos = StreamController<Map<String, dynamic>>.broadcast();
WebSocketChannel? canal;
Timer? reintento;

Color colorEstado(Object? s) => switch (s) {
      'available' => const Color(0xFF3DAA3A),
      'busy' => const Color(0xFFD9382C),
      'away' => const Color(0xFFF2A20D),
      _ => const Color(0xFF8A9BAA),
    };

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

Future<dynamic> subirArchivo(String metodo, String ruta, String archivo, String nombre, [Map<String, String>? campos]) async {
  final tipo = lookupMimeType(nombre) ?? 'application/octet-stream';
  final req = http.MultipartRequest(metodo, Uri.parse('https://$host/api/$ruta'));
  req.headers['Authorization'] = 'Bearer $token';
  if (campos != null) req.fields.addAll(campos);
  req.files.add(await http.MultipartFile.fromPath('file', archivo, filename: nombre, contentType: MediaType.parse(tipo)));
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 10)));
  dynamic datos;
  try {
    datos = jsonDecode(utf8.decode(res.bodyBytes));
  } catch (_) {}
  if (res.statusCode >= 300) throw ((datos is Map ? datos['error'] : null) ?? 'Error ${res.statusCode}');
  return datos;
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

String tam(num b) => b < 1048576 ? '${(b / 1024).ceil()} KB' : '${(b / 1048576).toStringAsFixed(1)} MB';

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

void aviso(BuildContext c, Object e) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('$e')));

PreferredSizeWidget barra(String titulo, [List<Widget>? acciones]) => AppBar(
      foregroundColor: Colors.white,
      actions: acciones,
      flexibleSpace: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BA3E0), azul]))),
      title: Text(titulo, style: const TextStyle(fontSize: 18)),
    );

AppLifecycleListener? ciclo;
void sonar(String n) {
  final p = AudioPlayer();
  p.onPlayerComplete.listen((_) => p.dispose());
  p.play(AssetSource('sonidos/$n.mp3')).catchError((_) {});
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  token = p.getString('token') ?? '';
  yo = p.getString('yo') ?? '';
  miNombre = p.getString('nombre') ?? '';
  if (!(p.getBool('auto') ?? true)) token = '';
  conectar();
  eventos.stream.listen((e) {
    if (e['type'] == 'message') sonar('mensaje');
    if (e['type'] == 'buzz') sonar('zumbido');
  });
  ciclo = AppLifecycleListener(onShow: () => sonar('abrir'));
  sonar('abrir');
  escucharLlamadas();
  runApp(MaterialApp(
    navigatorKey: nav,
    title: 'Messenger Casa',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: azul, scaffoldBackgroundColor: Colors.white),
    home: token.isEmpty ? const Entrar() : const Contactos(),
  ));
}

// ---------- Avatar con marco de cristal (el color indica el estado) ----------
class Avatar extends StatelessWidget {
  final String usuario;
  final int version;
  final double tam;
  final String estado;
  const Avatar(this.usuario, this.version, this.tam, this.estado, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = colorEstado(estado);
    final r = tam * 0.14;
    final fondo = Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8CC0EE), Color(0xFF2E6DB4)])),
      child: Icon(Icons.person, size: tam * 0.8, color: const Color(0xFFD6E9FB)),
    );
    return Container(
      width: tam,
      height: tam,
      padding: EdgeInsets.all(tam * 0.06),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r + 3),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(c, Colors.white, .5)!, c, Color.lerp(c, Colors.black, .3)!]),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(1, 2))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: Stack(fit: StackFit.expand, children: [
          version == 0
              ? fondo
              : Image.network('https://$host/api/avatar/$usuario?v=$version',
                  headers: {'Authorization': 'Bearer $token'},
                  fit: BoxFit.cover,
                  cacheWidth: (tam * 3).round(),
                  errorBuilder: (_, __, ___) => fondo),
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Color(0x59FFFFFF), Color(0x00FFFFFF)]))),
        ]),
      ),
    );
  }
}

// ---------- Inicio de sesión ----------
class Entrar extends StatefulWidget {
  const Entrar({super.key});
  @override
  State<Entrar> createState() => _Entrar();
}

class _Entrar extends State<Entrar> {
  final usuario = TextEditingController(), clave = TextEditingController(), nombre = TextEditingController(), codigo = TextEditingController();
  bool ocupado = false, nuevo = false, recordarme = false, recordarClave = false, auto = true;
  String estado = 'available';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        usuario.text = p.getString('u') ?? '';
        clave.text = p.getString('c') ?? '';
        recordarme = usuario.text.isNotEmpty;
        recordarClave = clave.text.isNotEmpty;
      });
    });
  }

  Future<void> entrar() async {
    setState(() => ocupado = true);
    try {
      final u = usuario.text.trim();
      if (nuevo) {
        await api('POST', 'register', {'username': u, 'password': clave.text, 'display_name': nombre.text, 'invite': codigo.text});
      }
      final r = await api('POST', 'login', {'username': u, 'password': clave.text});
      token = r['token'];
      yo = r['user']['username'];
      miNombre = r['user']['display_name'];
      await api('PUT', 'me', {'status': estado});
      final p = await SharedPreferences.getInstance();
      await p.setString('token', token);
      await p.setString('yo', yo);
      await p.setString('nombre', miNombre);
      await p.setString('u', recordarme ? u : '');
      await p.setString('c', recordarClave ? clave.text : '');
      await p.setBool('auto', auto);
      conectar();
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Contactos()));
    } catch (e) {
      if (mounted) {
        aviso(context, e);
        setState(() => ocupado = false);
      }
    }
  }

  Widget campo(String t, TextEditingController c, [bool oculto = false]) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t),
          TextField(controller: c, obscureText: oculto, autocorrect: false, decoration: const InputDecoration(isDense: true, filled: true, fillColor: Colors.white, border: OutlineInputBorder())),
        ]),
      );

  Widget casilla(String t, bool v, void Function(bool) f) => CheckboxListTile(
      dense: true, contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, title: Text(t), value: v, onChanged: (x) => setState(() => f(x!)));

  Widget enlace(String t, VoidCallback f) => TextButton(onPressed: f, child: Text(t));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: fondoAero,
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24), children: [
              const Center(child: Avatar('', 0, 120, 'available')),
              if (nuevo) campo('Tu nombre:', nombre),
              campo('Usuario:', usuario),
              campo('Contraseña:', clave, true),
              if (nuevo) campo('Código de invitación:', codigo),
              Row(children: [
                const Text('Estado:  '),
                DropdownButton<String>(
                    value: estado,
                    items: [for (final s in estados.entries) DropdownMenuItem(value: s.key, child: Text(s.value))],
                    onChanged: (v) => setState(() => estado = v!)),
              ]),
              casilla('Recordarme', recordarme, (v) => recordarme = v),
              casilla('Recordar mi contraseña', recordarClave, (v) => recordarClave = v),
              casilla('Iniciar sesión automáticamente', auto, (v) => auto = v),
              Center(child: OutlinedButton(onPressed: ocupado ? null : entrar, child: Text(ocupado ? 'Conectando...' : nuevo ? 'Crear cuenta' : 'Iniciar sesión'))),
              const SizedBox(height: 24),
              enlace('¿Olvidaste tu contraseña?', () => aviso(context, 'Pide al administrador que te la cambie.')),
              enlace('Estado del servicio', () async {
                try {
                  final r = await http.get(Uri.parse('https://$host/health')).timeout(const Duration(seconds: 10));
                  if (context.mounted) aviso(context, r.statusCode == 200 ? 'Servicio funcionando' : 'Servicio con problemas');
                } catch (_) {
                  if (context.mounted) aviso(context, 'No hay conexión con el servidor');
                }
              }),
              enlace(nuevo ? 'Ya tengo cuenta' : 'Obtener una cuenta nueva', () => setState(() => nuevo = !nuevo)),
            ]),
          ),
        ),
      );
}

// ---------- Lista de contactos ----------
class Contactos extends StatefulWidget {
  const Contactos({super.key});
  @override
  State<Contactos> createState() => _Contactos();
}

class _Contactos extends State<Contactos> {
  List lista = [];
  String miMensaje = '', filtro = '';
  final cerrados = <String>{};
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
      if (mounted) {
        setState(() {
          lista = r;
          miEstado = me['status'];
          miMensaje = me['status_text'] ?? '';
          miAvatar = me['avatar'] ?? 0;
        });
      }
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
    (await SharedPreferences.getInstance()).remove('token');
    if (mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const Entrar()), (_) => false);
    }
  }

  Future<void> elegirFoto(ImageSource origen) async {
    try {
      final x = await ImagePicker().pickImage(source: origen, maxWidth: 800, maxHeight: 800, imageQuality: 85);
      if (x == null) return;
      await subirArchivo('PUT', 'me/avatar', x.path, x.name);
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> quitarFoto() async {
    try {
      await api('DELETE', 'me/avatar');
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  void menuFoto() => showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
          child: Wrap(children: [
            ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Elegir de la galería'),
                onTap: () {
                  Navigator.pop(ctx);
                  elegirFoto(ImageSource.gallery);
                }),
            ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Hacer una foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  elegirFoto(ImageSource.camera);
                }),
            if (miAvatar != 0)
              ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Quitar mi foto'),
                  onTap: () {
                    Navigator.pop(ctx);
                    quitarFoto();
                  }),
          ]),
        ),
      );

  Future<void> editarMensaje() async {
    final c = TextEditingController(text: miMensaje);
    final t = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mensaje personal'),
        content: TextField(controller: c, maxLength: 120, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    if (t == null) return;
    try {
      await api('PUT', 'me', {'status_text': t});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Widget cabecera() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(onTap: menuFoto, child: Avatar(yo, miAvatar, 76, miEstado)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(miNombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 24, color: azulOscuro)),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  try {
                    await api('PUT', 'me', {'status': v});
                    cargar();
                  } catch (e) {
                    if (mounted) aviso(context, e);
                  }
                },
                itemBuilder: (_) => [for (final s in estados.entries) PopupMenuItem(value: s.key, child: Text(s.value))],
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('(${estados[miEstado] ?? ''})', style: const TextStyle(color: Colors.black54, fontSize: 15)),
                  const Icon(Icons.arrow_drop_down, color: azul),
                ]),
              ),
              GestureDetector(
                onTap: editarMensaje,
                child: Text(miMensaje.isEmpty ? '<Escribe un mensaje personal>' : miMensaje,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.black45, fontSize: 14, fontStyle: miMensaje.isEmpty ? FontStyle.italic : FontStyle.normal)),
              ),
              Row(children: [
                const Icon(Icons.mail_outline, color: azul, size: 20),
                Text(' (${lista.fold<int>(0, (t, c) => t + (c['unread'] as int))})'),
              ]),
            ]),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: azulOscuro),
            onSelected: (v) {
              if (v == 'foto') menuFoto();
              if (v == 'salir') salir();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'foto', child: Text('Cambiar mi foto')),
              PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          ),
        ]),
      );

  Widget grupo(String id, String titulo, List items) {
    final abierto = !cerrados.contains(id);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: () => setState(() {
          if (abierto) {
            cerrados.add(id);
          } else {
            cerrados.remove(id);
          }
        }),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 12, 4),
          child: Row(children: [
            Icon(abierto ? Icons.arrow_drop_down : Icons.arrow_right, color: azul),
            Text('$titulo (${items.length})', style: const TextStyle(color: azulOscuro, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
      if (abierto) for (final c in items) fila(c),
    ]);
  }

  Widget fila(Map c) {
    final off = c['status'] == 'offline';
    return InkWell(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
        cargar();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(children: [
          Stack(children: [
            Avatar(c['username'], c['avatar'] ?? 0, 48, c['status']),
            if (c['status'] == 'busy') const Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 9, backgroundColor: Colors.white, child: Icon(Icons.access_time, size: 16))),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['display_name']} (${estados[c['status']] ?? 'Desconectado'})',
                  style: TextStyle(fontSize: 16, color: off ? Colors.grey.shade600 : Colors.black87)),
              if ((c['status_text'] ?? '') != '')
                Text(c['status_text'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            ]),
          ),
          if (c['unread'] > 0) Badge(label: Text('${c['unread']}')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibles = lista.where((c) => '${c['display_name']}'.toLowerCase().contains(filtro.toLowerCase())).toList();
    final conectados = visibles.where((c) => c['status'] != 'offline').toList();
    final desconectados = visibles.where((c) => c['status'] == 'offline').toList();
    return Scaffold(
      body: Container(
        decoration: fondoAero,
        child: SafeArea(
          child: Column(children: [
            cabecera(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: TextField(
                onChanged: (v) => setState(() => filtro = v),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'Buscar contactos...',
                  prefixIcon: const Icon(Icons.search, color: azul),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: borde)),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: cargar,
                child: ListView(children: [
                  grupo('on', 'Conectados', conectados),
                  grupo('off', 'Desconectados', desconectados),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------- Ventana de conversación ----------
class Chat extends StatefulWidget {
  final Map contacto;
  const Chat(this.contacto, {super.key});
  @override
  State<Chat> createState() => _Chat();
}

class _Chat extends State<Chat> {
  final texto = TextEditingController();
  late Map contacto = widget.contacto;
  List mensajes = [];
  bool escribiendo = false, enviando = false, subiendo = false, emojis = false;
  Map? pend; // archivo elegido, pendiente de enviar
  Timer? apagar;
  DateTime ultimoAviso = DateTime(2000);
  StreamSubscription? sub;
  String get otro => contacto['username'];
  double salto = 0;
  DateTime ultimoZumbido = DateTime(2000);

  Future<void> temblar() async {
    for (var i = 0; i < 12 && mounted; i++) {
      setState(() => salto = i.isEven ? 10 : -10);
      await Future.delayed(const Duration(milliseconds: 50));
    }
    if (mounted) setState(() => salto = 0);
  }

  void zumbar() {
    if (contacto['status'] == 'offline') return aviso(context, 'No está conectado.');
    if (DateTime.now().difference(ultimoZumbido).inSeconds < 5) return;
    ultimoZumbido = DateTime.now();
    canal?.sink.add(jsonEncode({'type': 'buzz', 'to': otro}));
    sonar('zumbido');
    temblar();
    aviso(context, 'Has enviado un zumbido.');
  }

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (e['type'] == 'buzz' && e['from'] == otro) {
        temblar();
        aviso(context, '${contacto['display_name']} te ha enviado un zumbido.');
      } else if (e['type'] == 'typing' && e['from'] == otro) {
        setState(() => escribiendo = true);
        apagar?.cancel();
        apagar = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => escribiendo = false);
        });
      } else if (e['type'] == 'presence' && e['user']['username'] == otro) {
        setState(() => contacto = {...contacto, ...(e['user'] as Map)});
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
    if (enviando || subiendo || (t.isEmpty && pend == null)) return;
    enviando = true;
    try {
      if (pend != null) {
        setState(() => subiendo = true);
        await subirArchivo('POST', 'messages/$otro', pend!['path'], pend!['name'], {'text': t});
        pend = null;
      } else {
        await api('POST', 'messages/$otro', {'text': t});
      }
      texto.clear();
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    enviando = false;
    if (mounted) setState(() => subiendo = false);
  }

  Future<void> adjuntar(FileType tipo) async {
    try {
      final r = await FilePicker.platform.pickFiles(type: tipo);
      final f = r?.files.single;
      if (f == null || f.path == null) return;
      if (f.size > maxMb * 1024 * 1024) {
        if (mounted) aviso(context, 'El archivo supera los $maxMb MB.');
        return;
      }
      final mime = lookupMimeType(f.name) ?? '';
      final kind = mime == 'image/svg+xml' ? 'file' : (mime.startsWith('image/') ? 'image' : (mime.startsWith('video/') ? 'video' : 'file'));
      if (mounted) setState(() => pend = {'path': f.path!, 'name': f.name, 'size': f.size, 'kind': kind});
    } catch (e) {
      if (mounted) aviso(context, e);
    }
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

  Widget miniaturaVideo(Map f) => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VisorVideo(f))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 220,
            height: 140,
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Colors.black87),
              if (f['thumb'] != null)
                Image.network('https://$host${f['thumb']}',
                    headers: {'Authorization': 'Bearer $token'}, fit: BoxFit.cover, cacheWidth: 660, errorBuilder: (_, __, ___) => const SizedBox()),
              const Center(child: CircleAvatar(radius: 26, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, color: Colors.white, size: 34))),
              Positioned(right: 8, bottom: 6, child: Text(tam(f['size']), style: const TextStyle(color: Colors.white, fontSize: 12))),
            ]),
          ),
        ),
      );

  Widget cuerpo(Map m, bool mio) {
    final color = mio ? Colors.black : azul;
    final estilo = TextStyle(fontSize: 16, color: color);
    final f = m['file'];
    final t = '${m['text'] ?? ''}';
    if (f == null) return SelectableText(t, style: estilo);
    Widget adj;
    if (m['type'] == 'image') {
      adj = imagen(f);
    } else if (m['type'] == 'video') {
      adj = miniaturaVideo(f);
    } else {
      final audio = m['type'] == 'audio';
      adj = InkWell(
        onTap: () => abrirArchivo(f),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: celeste, borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(audio ? Icons.mic : Icons.insert_drive_file, color: azul),
            const SizedBox(width: 8),
            Flexible(child: Text('${audio ? 'Nota de voz' : f['name']} · ${tam(f['size'])}', style: TextStyle(color: color))),
          ]),
        ),
      );
    }
    if (t.isEmpty) return adj;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [adj, const SizedBox(height: 4), SelectableText(t, style: estilo)]);
  }

  Widget linea(Map m) {
    final mio = m['from'] == yo;
    final h = DateTime.fromMillisecondsSinceEpoch(m['created_at']);
    final hora = '${h.day}/${h.month} ${h.hour}:${h.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${mio ? miNombre : contacto['display_name']} dice:  ($hora)${mio && m['read_at'] != null ? '  ✓ leído' : ''}',
            style: const TextStyle(color: Colors.grey, fontSize: 12)),
        Padding(padding: const EdgeInsets.only(left: 12), child: cuerpo(m, mio)),
      ]),
    );
  }

  Widget vistaPrevia() {
    final p = pend!;
    Widget mini;
    switch (p['kind']) {
      case 'image':
        mini = Image.file(File(p['path']), fit: BoxFit.cover, cacheWidth: 240);
        break;
      case 'video':
        mini = Stack(fit: StackFit.expand, children: [
          PrevVideo(p['path']),
          const Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 30)),
        ]);
        break;
      default:
        mini = const ColoredBox(color: celeste, child: Icon(Icons.insert_drive_file, color: azul, size: 34));
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(width: 72, height: 72, child: mini)),
        const SizedBox(width: 10),
        Expanded(child: Text('${p['name']}\n${tam(p['size'])}', maxLines: 3, overflow: TextOverflow.ellipsis)),
        IconButton(icon: const Icon(Icons.close), onPressed: subiendo ? null : () => setState(() => pend = null)),
      ]),
    );
  }

  Widget panelEmojis() => Container(
        height: 150,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
        child: GridView.count(crossAxisCount: 8, children: [
          for (final e in emojisLista)
            InkWell(
              onTap: () {
                texto.text += e;
                texto.selection = TextSelection.collapsed(offset: texto.text.length);
              },
              child: Center(child: Text(e, style: const TextStyle(fontSize: 24))),
            ),
        ]),
      );

  Widget cabecera() => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back, color: azulOscuro), onPressed: () => Navigator.pop(context)),
          Avatar(otro, contacto['avatar'] ?? 0, 76, '${contacto['status']}'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${contacto['display_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, color: azulOscuro)),
              Text('(${estados[contacto['status']] ?? 'Desconectado'})', style: const TextStyle(color: Colors.black54)),
              if ((contacto['status_text'] ?? '') != '')
                Text(contacto['status_text'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black45, fontSize: 13)),
            ]),
          ),
        ]),
      );

  Widget compositor() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Avatar(yo, miAvatar, 56, miEstado),
          const SizedBox(width: 8),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(children: [
                for (final v in [false, true])
                  IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(v ? Icons.videocam : Icons.call, color: Colors.green),
                      onPressed: () => contacto['status'] == 'offline' ? aviso(context, 'No está conectado.') : llamar(otro, '${contacto['display_name']}', v)),
                IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.emoji_emotions, color: Colors.amber),
                    onPressed: () => setState(() => emojis = !emojis)),
                IconButton(visualDensity: VisualDensity.compact, icon: const Text('🫨', style: TextStyle(fontSize: 22)), onPressed: zumbar),
                IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.attach_file, color: azul),
                    onPressed: subiendo ? null : menuAdjuntar),
              ]),
              TextField(
                controller: texto,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  hintText: pend != null ? 'Añade un comentario...' : 'Escribe un mensaje',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: borde)),
                ),
                onChanged: (_) {
                  if (DateTime.now().difference(ultimoAviso).inSeconds < 2) return;
                  ultimoAviso = DateTime.now();
                  canal?.sink.add(jsonEncode({'type': 'typing', 'to': otro}));
                },
              ),
            ]),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: subiendo ? null : enviar,
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE6F1FB), foregroundColor: azulOscuro, side: const BorderSide(color: Color(0xFF7FA9D3))),
            child: const Text('Enviar'),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final off = contacto['status'] == 'offline';
    return Transform.translate(offset: Offset(salto, 0), child: Scaffold(
      body: Container(
        decoration: fondoAero,
        child: SafeArea(
          child: Column(children: [
            cabecera(),
            if (off)
              Container(
                margin: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: const Color(0xFFFFF8C6), border: Border.all(color: const Color(0xFFE5D56B)), borderRadius: BorderRadius.circular(4)),
                child: Row(children: [
                  const Icon(Icons.info, color: azul, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${contacto['display_name']} está desconectado. Verá tus mensajes cuando se conecte.', style: const TextStyle(fontSize: 13))),
                ]),
              ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(8, 2, 8, 4),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: mensajes.length,
                  itemBuilder: (_, i) => linea(mensajes[mensajes.length - 1 - i]),
                ),
              ),
            ),
            if (escribiendo)
              Padding(
                padding: const EdgeInsets.only(left: 12, bottom: 4),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('${contacto['display_name']} está escribiendo un mensaje...',
                        style: const TextStyle(color: Colors.black54, fontSize: 12, fontStyle: FontStyle.italic))),
              ),
            if (subiendo) const LinearProgressIndicator(),
            if (pend != null) vistaPrevia(),
            if (emojis) panelEmojis(),
            compositor(),
          ]),
        ),
      ),
    ));
  }
}

// ---------- Visores ----------
class Visor extends StatelessWidget {
  final Map f;
  const Visor(this.f, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text('${f['name']}', style: const TextStyle(fontSize: 14))),
        body: InteractiveViewer(
          maxScale: 6,
          child: Image.network('https://$host${f['url']}',
              headers: {'Authorization': 'Bearer $token'},
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white, size: 64)),
        ),
      );
}

class VisorVideo extends StatefulWidget {
  final Map f;
  const VisorVideo(this.f, {super.key});
  @override
  State<VisorVideo> createState() => _VisorVideo();
}

class _VisorVideo extends State<VisorVideo> {
  late final VideoPlayerController c;
  bool listo = false, fallo = false;

  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.networkUrl(Uri.parse('https://$host${widget.f['url']}'), httpHeaders: {'Authorization': 'Bearer $token'});
    c.addListener(() {
      if (mounted) setState(() {});
    });
    c.initialize().then((_) {
      if (mounted) {
        setState(() => listo = true);
        c.play();
      }
    }).catchError((_) {
      if (mounted) setState(() => fallo = true);
    });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text('${widget.f['name']}', style: const TextStyle(fontSize: 14))),
        body: fallo
            ? const Center(child: Text('No se pudo reproducir el vídeo.', style: TextStyle(color: Colors.white)))
            : !listo
                ? const Center(child: CircularProgressIndicator())
                : Column(children: [
                    Expanded(child: Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)))),
                    VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.all(12)),
                    IconButton(
                        icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 40),
                        onPressed: () => c.value.isPlaying ? c.pause() : c.play()),
                    const SizedBox(height: 12),
                  ]),
      );
}

// Primer fotograma del vídeo elegido, antes de enviarlo
class PrevVideo extends StatefulWidget {
  final String ruta;
  const PrevVideo(this.ruta, {super.key});
  @override
  State<PrevVideo> createState() => _PrevVideo();
}

class _PrevVideo extends State<PrevVideo> {
  late final VideoPlayerController c = VideoPlayerController.file(File(widget.ruta));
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
      : const ColoredBox(color: Colors.black87);
}
