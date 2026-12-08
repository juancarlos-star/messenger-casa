import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'llamada.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  static const _azulTexto = Color(0xFF1B4A8A);
  static const _bordeChat = Color(0xFF9DB7D5);

  void llamarA(bool video) =>
      contacto['status'] == 'offline' ? aviso(context, 'No está conectado.') : llamar(otro, '${contacto['display_name']}', video);

  Widget cabecera() {
    final estado = estados[contacto['status']] ?? 'Desconectado';
    return Container(
      height: 48,
      decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFBFD8F1), Color(0xFFE9F1FB)])),
      child: Row(children: [
        IconButton(
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.arrow_left, size: 40, color: Color(0xFF1E73D2)),
            onPressed: () => Navigator.pop(context)),
        Icon(Icons.person, size: 30, color: colorEstado(contacto['status'])),
        const SizedBox(width: 8),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${contacto['display_name']} ($estado)',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.black)),
            if ((contacto['status_text'] ?? '') != '')
              Text(contacto['status_text'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Colors.black54)),
          ]),
        ),
      ]),
    );
  }

  Widget botonSuperior(IconData icono, Color color, String texto, VoidCallback? accion) => Expanded(
        child: InkWell(
          onTap: accion,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icono, size: 30, color: accion == null ? Colors.grey : color),
            const SizedBox(height: 2),
            Text(texto, style: const TextStyle(fontSize: 13, color: _azulTexto)),
          ]),
        ),
      );

  Widget barraBotones() => Container(
        height: 56,
        decoration: const BoxDecoration(color: Color(0xFFF2F6FB), border: Border(bottom: BorderSide(color: Color(0xFFB5CBE4)))),
        child: Row(children: [
          botonSuperior(Icons.call, const Color(0xFF3A9B3A), 'Llamar', () => llamarA(false)),
          botonSuperior(Icons.videocam, const Color(0xFF2D6CB3), 'Videollamada', () => llamarA(true)),
          botonSuperior(Icons.folder_open, const Color(0xFFE0A21B), 'Enviar archivos', subiendo ? null : menuAdjuntar),
        ]),
      );

  Widget filaHerramientas() => Row(children: [
        InkWell(
          onTap: () => setState(() => emojis = !emojis),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 8, 6),
            child: Row(children: [Icon(Icons.emoji_emotions, color: Colors.amber, size: 24), Icon(Icons.arrow_drop_down, size: 18, color: Colors.black54)]),
          ),
        ),
        InkWell(
          onTap: zumbar,
          child: const Padding(
            padding: EdgeInsets.all(6),
            child: Row(children: [Text('🫨', style: TextStyle(fontSize: 22)), SizedBox(width: 4), Text('Zumbido', style: TextStyle(fontSize: 15))]),
          ),
        ),
      ]);

  Widget botonEnviar() {
    final activo = !subiendo;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: activo ? enviar : null,
        borderRadius: BorderRadius.circular(4),
        child: Ink(
          width: 66,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFF8E8F8F)),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8F8F8), Color(0xFFDADADA)]),
          ),
          child: Center(child: Text('Enviar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: activo ? Colors.black : Colors.black38))),
        ),
      ),
    );
  }

  Widget entrada() {
    final campo = OutlineInputBorder(borderRadius: BorderRadius.circular(3), borderSide: const BorderSide(color: _bordeChat));
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: SizedBox(
          height: 64,
          child: TextField(
            controller: texto,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.all(8),
              hintText: pend != null ? 'Añade un comentario...' : null,
              border: campo,
              enabledBorder: campo,
              focusedBorder: campo,
            ),
            onChanged: (_) {
              if (DateTime.now().difference(ultimoAviso).inSeconds < 2) return;
              ultimoAviso = DateTime.now();
              canal?.sink.add(jsonEncode({'type': 'typing', 'to': otro}));
            },
          ),
        ),
      ),
      const SizedBox(width: 6),
      botonEnviar(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final off = contacto['status'] == 'offline';
    final nombre = '${contacto['display_name']}';
    return Transform.translate(
      offset: Offset(salto, 0),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xFFD5E5F7),
          body: Column(children: [
            Container(height: MediaQuery.of(context).padding.top, color: const Color(0xFF2A6AB0)),
            cabecera(),
            barraBotones(),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD5E5F7), Color(0xFFEEF4FC)])),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 2, bottom: 4),
                            child: Text('Para: $nombre', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: Colors.black87)),
                          ),
                          if (off)
                            Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                  color: const Color(0xFFFFF8C6), border: Border.all(color: const Color(0xFFE5D56B)), borderRadius: BorderRadius.circular(3)),
                              child: Row(children: [
                                const Icon(Icons.info, color: azul, size: 20),
                                const SizedBox(width: 8),
                                Expanded(child: Text('$nombre está desconectado. Verá tus mensajes cuando se conecte.', style: const TextStyle(fontSize: 13))),
                              ]),
                            ),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _bordeChat), borderRadius: BorderRadius.circular(3)),
                              child: ListView.builder(
                                reverse: true,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                itemCount: mensajes.length + 1,
                                itemBuilder: (_, i) => i == mensajes.length
                                    ? const Padding(
                                        padding: EdgeInsets.fromLTRB(14, 6, 14, 10),
                                        child: Text(
                                            'Nunca facilites tu contraseña ni el número de tu tarjeta de crédito en una conversación de mensajería instantánea.',
                                            style: TextStyle(fontSize: 14, color: Color(0xFF6B6B6B))),
                                      )
                                    : linea(mensajes[mensajes.length - 1 - i]),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 20,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Text(escribiendo ? '$nombre está escribiendo un mensaje...' : '',
                                    style: const TextStyle(color: Colors.black54, fontSize: 12, fontStyle: FontStyle.italic)),
                              ),
                            ),
                          ),
                          if (subiendo) const LinearProgressIndicator(),
                          if (pend != null) vistaPrevia(),
                          if (emojis) panelEmojis(),
                          filaHerramientas(),
                          entrada(),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: SizedBox(
                          width: 72,
                          child: Column(children: [
                            Avatar(otro, contacto['avatar'] ?? 0, 68, '${contacto['status']}'),
                            const Spacer(),
                            Avatar(yo, miAvatar, 68, miEstado),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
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
