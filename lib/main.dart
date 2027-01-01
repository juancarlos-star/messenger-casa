import 'package:share_plus/share_plus.dart';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'album.dart';
import 'ayudas.dart';
import 'candado.dart';
import 'cuenta.dart';
import 'google.dart';
import 'gmail.dart';
import 'noticias.dart';
import 'dibujo.dart';
import 'destacados.dart';
import 'historias.dart';
import 'silencios.dart';
import 'enlaces.dart';
import 'fuentes.dart';
import 'funciones.dart';
import 'gifs.dart';
import 'duracion.dart';
import 'fondo_vivo.dart';
import 'guino_propio.dart';
import 'invitaciones.dart';
import 'divertido.dart';
import 'sos.dart';
import 'divertido.dart' as divertido;
import 'guinos.dart';
import 'invitar.dart';
import 'juegos.dart';
import 'grabar.dart';
import 'biblioteca.dart';
import 'llamada.dart';
import 'llamada_grupo.dart';
import 'menu_plus.dart';
import 'perdidas.dart';
import 'calendario.dart';
import 'hojas.dart';
import 'permisos.dart';
import 'presencia.dart';
import 'estado.dart';
import 'push.dart';
import 'wlm.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:open_filex/open_filex.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const host = 'msn.jctecnologia.xyz';
const azul = Color(0xFF1F5FA8);
const azulOscuro = Color(0xFF1B3F6B);
const celeste = Color(0xFFD6E9FB);
const borde = Color(0xFF9FC3E4);
const maxMb = 1000000; // sin límite práctico
const estados = {'available': 'Disponible', 'busy': 'Ocupado', 'away': 'Ausente', 'invisible': 'Invisible'};
const fondoAero = BoxDecoration(
    gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFBFDDF6), Color(0xFFE6F2FC), Colors.white],
        stops: [0, .35, 1]));
const emojisLista = ['😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣', '😊', '😇', '🙂', '🙃', '😉', '😌', '😍', '🥰', '😘', '😗', '😙', '😚', '😋', '😛', '😝', '😜', '🤪', '🤨', '🧐', '🤓', '😎', '🤩', '🥳', '😏', '😒', '😞', '😔', '😟', '😕', '🙁', '😣', '😖', '😫', '😩', '🥺', '😢', '😭', '😤', '😠', '😡', '🤬', '🤯', '😳', '🥵', '🥶', '😱', '😨', '😰', '😥', '😓', '🤗', '🤔', '🤭', '🤫', '🤥', '😶', '😐', '😑', '😬', '🙄', '😯', '😦', '😧', '😮', '😲', '🥱', '😴', '🤤', '😪', '😵', '🤐', '🥴', '🤢', '🤮', '🤧', '😷', '🤒', '🤕', '🤑', '🤠', '😈', '👿', '👹', '👺', '🤡', '💩', '👻', '💀', '👽', '🤖', '🎃', '😺', '😸', '😹', '😻', '😼', '🙈', '🙉', '🙊', '👶', '👦', '👧', '👨', '👩', '👍', '👎', '👌', '✌️', '🤞', '🤟', '🤘', '🤙', '👈', '👉', '👆', '👇', '☝️', '✋', '🤚', '🖐️', '👋', '🤝', '👏', '🙌', '👐', '🙏', '💪', '✍️', '💅', '🤳', '👀', '👂', '👃', '👄', '🧠', '🦷', '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍', '💔', '❣️', '💕', '💞', '💓', '💗', '💖', '💘', '💝', '💯', '💢', '💥', '💫', '💦', '💤', '🔥', '🐶', '🐱', '🐭', '🐹', '🐰', '🦊', '🐻', '🐼', '🐨', '🐯', '🦁', '🐮', '🐷', '🐸', '🐵', '🐔', '🐧', '🐦', '🐤', '🦆', '🦉', '🐴', '🦄', '🐝', '🐛', '🦋', '🐌', '🐞', '🐜', '🐢', '🐍', '🐙', '🐠', '🐟', '🐬', '🐳', '🦈', '🐊', '🐘', '🦒', '🌹', '🌸', '🌼', '🌻', '🌷', '🌴', '🌵', '🍀', '☀️', '🌙', '⭐', '🌟', '⚡', '☁️', '🌈', '❄️', '🍎', '🍌', '🍉', '🍓', '🍒', '🍍', '🥑', '🍅', '🍔', '🍟', '🍕', '🌭', '🌮', '🍗', '🥩', '🍝', '🍦', '🍩', '🍪', '🎂', '🍫', '🍭', '☕', '🍺', '🎉', '🎁', '🎈', '🎵', '🎶', '🎮', '⚽', '🏀', '🚗', '✈️', '🏠', '📱', '💻', '📷', '🎧', '💡', '💰', '🎓', '🏆', '⏰', '🔔', '🔑', '✅', '❌', '⚠️', '❓', '❗', '➕', '➖', '✔️', '➡️', '🔙', '🎤', '🎬', '📞', '📅', '🌍', '🇻🇪', '🇪🇸', '🕐'];

String token = '', yo = '', miNombre = '', miEstado = 'available';
int miAvatar = 0;
// Permiso que da el servidor a la cuenta del dueño (grabaciones e invitaciones de alta)
bool soyDueno = false;
bool soyFamilia = false; // álbum, compra, citas, batería y NAS

// Nombres visibles de mis amigos, para no enseñar nombres de usuario
final nombres = <String, String>{};
String nombreDe(Object? u) => nombres['$u'] ?? '$u';
void anotarNombres(List l) {
  for (final c in l) {
    nombres['${c['username']}'] = '${c['display_name']}';
  }
}

// A quién se le puede enviar o compartir algo: ni "Casa" ni los bloqueados
Future<List> misAmigos() async {
  final l = await api('GET', 'contacts') as List;
  anotarNombres(l);
  return l.where((c) => c['username'] != 'casa_nas' && c['blocked'] != true).toList();
}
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
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(hours: 6)));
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
  // El ping detecta en pocos segundos que el teléfono se ha quedado sin internet
  final c = IOWebSocketChannel.connect(Uri.parse('wss://$host/ws?token=$token'),
      pingInterval: const Duration(seconds: 10), connectTimeout: const Duration(seconds: 15));
  canal = c;
  c.ready.then((_) {
    if (canal == c) {
      hayConexion.value = true;
      actividadPendiente();
    }
  }).catchError((_) {});
  void caido() {
    if (canal != c || token.isEmpty) return;
    hayConexion.value = false;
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
const nativo = MethodChannel('msn/apps');
final chatsAbiertos = <String>[];

// Ventana emergente estilo Live Messenger (salvo que ya estés viendo ese chat)
void emergente(Map m) {
  if (m['from'] == yo) {
    sonidoNativo('mensaje');
    return;
  }
  if (enLlamada) return; // con una llamada sonando no salen avisos de mensaje encima
  final clave = '${m['group'] ?? m['from']}';
  if (estaSilenciado(clave)) return;
  final estadoApp = WidgetsBinding.instance.lifecycleState;
  final visible = estadoApp == null || estadoApp == AppLifecycleState.resumed;
  if (visible && chatsAbiertos.isNotEmpty && chatsAbiertos.last == clave) {
    sonidoNativo('mensaje');
    return;
  }
  var t = '${m['text'] ?? ''}';
  if (t.isEmpty) t = m['file'] != null ? 'Te ha enviado un archivo.' : 'Te ha enviado un mensaje.';
  nativo.invokeMethod('emergente', {'usuario': '${m['from']}', 'chat': clave, 'texto': t}).catchError((_) => null);
}
bool enSelector = false;

// Al elegir una foto o un archivo la app sale y vuelve: no debe sonar "abrir" en ese caso.
Future<T> sinSonido<T>(Future<T> Function() f) async {
  enSelector = true;
  try {
    return await f();
  } finally {
    Future.delayed(const Duration(seconds: 2), () => enSelector = false);
  }
}

void sonar(String n) {
  final p = AudioPlayer();
  p.onPlayerComplete.listen((_) => p.dispose());
  p.play(AssetSource('sonidos/$n.mp3')).catchError((_) {});
}

// El zumbido se deja cargado para que suene al instante
Future<int> arranqueZumbido = Future.value(0);

Future<void> sonidoNativo(String n) => nativo.invokeMethod('sonido', n).then((_) {}).catchError((_) {});

Future<int> sonarZumbido() => arranqueZumbido = sonidoNativo('zumbido').then((_) => 0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // La app se queda siempre en vertical aunque se gire el teléfono
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final p = await SharedPreferences.getInstance();
  divertido.p = p;
  token = p.getString('token') ?? '';
  yo = p.getString('yo') ?? '';
  miNombre = p.getString('nombre') ?? '';
  soyDueno = p.getBool('dueno') ?? false;
  soyFamilia = p.getBool('familia') ?? soyDueno;
  if (!(p.getBool('auto') ?? true)) token = '';
  await iniciarCandado();
  await iniciarPush();
  sonidoNativo('cargar');
  conectar();
  iniciarPresencia();
  iniciarBateria();
  iniciarGuardados();
  eventos.stream.listen((e) {
    if (e['type'] == 'message' && !eventoEsGuino(e)) {
      emergente(e['message']);
      if ('${e['message']['text']}'.startsWith('📅[rec ')) canalRec.invokeMethod('recibir', '${e['message']['text']}');
      if ('${e['message']['text']}'.startsWith(marcaSos)) alarmaSos();
      if ('${e['message']['text']}'.startsWith('⏰ Recordatorio:')) sonarZumbido();
    }
    if (e['type'] == 'buzz' && !estaSilenciado(e['from'])) sonarZumbido();
    if (e['type'] == 'hello') cargarSilencios();
  });
  ciclo = AppLifecycleListener(onShow: () {
    candadoAlVolver();
    if (!enSelector) {
      sonar('abrir');
      enviarBateria();
      alAbrir(); // vuelve a Disponible si estaba en Ausente
      // Si Android cortó la conexión mientras estaba en segundo plano, se reconecta ya
      if (token.isNotEmpty && !hayConexion.value) conectar();
    }
  }, onHide: () {
    if (!enSelector && !enLlamada) candadoAlSalir();
    // Segundo plano: Ausente al momento (salvo al elegir foto/archivo o durante una llamada)
    if (!enSelector && !enLlamada) alSegundoPlano();
  });
  sonar('abrir');
  escucharLlamadas();
  escucharLlamadasGrupo();
  runApp(MaterialApp(
    navigatorKey: nav,
    title: 'Messenger',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: azul, scaffoldBackgroundColor: Colors.white),
    // Cualquier toque en la pantalla cuenta como actividad (reinicia los 2 minutos)
    builder: (c, hijo) => Listener(behavior: HitTestBehavior.translucent, onPointerDown: (_) => actividad(), child: Candado(conSesion: () => token.isNotEmpty, hijo: hijo!)),
    home: token.isEmpty ? const Entrar() : const Contactos(),
  ));
  WidgetsBinding.instance.addPostFrameCallback((_) => guiaPermisos());
}

// ---------- Foto redonda con aro blanco; la bolita indica el estado ----------
class Avatar extends StatelessWidget {
  final String usuario;
  final int version;
  final double tam;
  final String estado;
  final bool punto;
  const Avatar(this.usuario, this.version, this.tam, this.estado, {this.punto = true, super.key});

  @override
  Widget build(BuildContext context) {
    final clave = const {'available', 'away', 'busy'}.contains(estado) ? estado : 'offline';
    const vacio = ColoredBox(color: Color(0xFFE6F3FF), child: FittedBox(child: Icon(Icons.person, color: Color(0xFF8A97A8))));
    return SizedBox(
      width: tam,
      height: tam,
      child: Stack(children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.all(tam * .012),
            child: ClipOval(
              child: version == 0
                  ? vacio
                  : Image.network('https://$host/api/avatar/$usuario?v=$version',
                      headers: {'Authorization': 'Bearer $token'},
                      fit: BoxFit.cover,
                      cacheWidth: (tam * 3).round(),
                      errorBuilder: (_, __, ___) => vacio),
            ),
          ),
        ),
        Positioned.fill(child: Image.asset('assets/imagenes/circulo_foto.png', filterQuality: FilterQuality.medium)),
        if (punto)
          Positioned(
            right: 0,
            bottom: 0,
            width: tam * .27,
            height: tam * .27,
            child: Container(
              padding: EdgeInsets.all(tam * .025),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Image.asset('assets/imagenes/ui_punto_$clave.png'),
            ),
          ),
      ]),
    );
  }
}

class Entrar extends StatefulWidget {
  const Entrar({super.key});
  @override
  State<Entrar> createState() => _Entrar();
}

class _Entrar extends State<Entrar> {
  final usuario = TextEditingController(), clave = TextEditingController();
  bool ocupado = false, recordarme = false, recordarClave = false, auto = true;
  String estado = 'available';

  static const _enlace = Color(0xFF0066CC);
  static const _textoOscuro = Color(0xFF1E1E1E);
  static const _bordeCaja = Color(0xFF9DB2CC);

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

  // Deja abierta la sesión que ha devuelto el servidor
  Future<void> _abrir(Map r) async {
    token = r['token'];
    yo = r['user']['username'];
    miNombre = r['user']['display_name'];
    miAvatar = 0;
    soyDueno = r['user']['dueno'] == true;
    soyFamilia = r['user']['familia'] == true;
    await cambiarCuenta(yo); // cada cuenta, su configuración
    await olvidarAutoAusente();
    await api('PUT', 'me', {'status': estado});
    final p = await SharedPreferences.getInstance();
    await p.setString('token', token);
    await p.setString('yo', yo);
    await p.setBool('dueno', soyDueno);
    await p.setBool('familia', soyFamilia);
    await p.setString('nombre', miNombre);
    await p.setBool('auto', auto);
    conectar();
    actividad();
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Contactos()));
  }

  Future<void> _intentar(Future<void> Function() f) async {
    setState(() => ocupado = true);
    try {
      await f();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => ocupado = false);
  }

  Future<void> entrar() => _intentar(() async {
        final u = usuario.text.trim();
        final r = await api('POST', 'login', {'username': u, 'password': clave.text});
        final p = await SharedPreferences.getInstance();
        await p.setString('u', recordarme ? u : '');
        await p.setString('c', recordarClave ? clave.text : '');
        await _abrir(r);
      });

  Future<void> entrarGoogle() => _intentar(() async {
        await cerrarGoogle(); // así siempre deja elegir la cuenta
        final idToken = await tokenGoogle();
        var r = await api('POST', 'google', {'idToken': idToken});
        if (r['falta'] == 'codigo') {
          if (!mounted) return;
          final codigo = await _pedirCodigo('${r['email']}');
          if (codigo == null || codigo.trim().isEmpty) return;
          r = await api('POST', 'google', {'idToken': idToken, 'codigo': codigo});
        }
        await _abrir(r);
      });

  Future<String?> _pedirCodigo(String email) {
    var codigo = '';
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Código de invitación'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$email todavía no tiene cuenta. Escribe el código que te han enviado.\n\nSi ya tenías cuenta, cancela, entra con tu usuario y vincula tu Gmail en Amigos.'),
          TextField(autocorrect: false, textCapitalization: TextCapitalization.characters, onChanged: (v) => codigo = v),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, codigo), child: const Text('Entrar')),
        ],
      ),
    );
  }

  Future<void> estadoServidor() async {
    try {
      final r = await http.get(Uri.parse('https://$host/health')).timeout(const Duration(seconds: 10));
      if (mounted) aviso(context, r.statusCode == 200 ? 'Servicio funcionando' : 'Servicio con problemas');
    } catch (_) {
      if (mounted) aviso(context, 'No hay conexión con el servidor');
    }
  }

  // ----- piezas con el aspecto de la ventana de Windows Live Messenger (medidas sobre el fondo de 756 x 1344) -----
  TextStyle _txt(double s, {Color color = _textoOscuro, FontWeight? peso}) => TextStyle(fontSize: 23 * s, color: color, fontWeight: peso);

  Widget _enlaceTexto(double s, String t, VoidCallback f) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: f,
        child: Padding(padding: EdgeInsets.symmetric(vertical: 8 * s, horizontal: 4 * s), child: Text(t, style: _txt(s, color: _enlace))),
      );

  Widget _caja(double s, TextEditingController c, String pista, {bool oculto = false, bool flecha = false, TextInputAction? accion, VoidCallback? alEnviar}) {
    final borde = OutlineInputBorder(borderRadius: BorderRadius.circular(2), borderSide: const BorderSide(color: _bordeCaja));
    return SizedBox(
      height: 62 * s,
      child: TextField(
        controller: c,
        obscureText: oculto,
        autocorrect: false,
        enableSuggestions: false,
        textAlignVertical: TextAlignVertical.center,
        textInputAction: accion,
        onSubmitted: alEnviar == null ? null : (_) => alEnviar?.call(),
        style: _txt(s),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          hintText: pista,
          hintStyle: TextStyle(fontSize: 22 * s, fontStyle: FontStyle.italic, color: const Color(0xFF8C8C8C)),
          contentPadding: EdgeInsets.symmetric(horizontal: 14 * s),
          suffixIcon: flecha ? Icon(Icons.arrow_drop_down, size: 30 * s, color: const Color(0xFF3C3C3C)) : null,
          suffixIconConstraints: BoxConstraints(minWidth: 40 * s, minHeight: 0),
          border: borde,
          enabledBorder: borde,
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(2), borderSide: const BorderSide(color: Color(0xFF4C92D8), width: 1.3)),
        ),
      ),
    );
  }

  Widget _marca(double s, String t, bool v, void Function(bool) f) => InkWell(
        onTap: () => setState(() => f(!v)),
        child: SizedBox(
          height: 56 * s,
          child: Row(children: [
            Container(
              width: 26 * s,
              height: 26 * s,
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFF8E9BAB)), borderRadius: BorderRadius.circular(2)),
              child: v ? Icon(Icons.check, size: 22 * s, color: const Color(0xFF2A6EBB)) : null,
            ),
            SizedBox(width: 12 * s),
            Expanded(child: Text(t, style: _txt(s))),
          ]),
        ),
      );

  Widget _punto(double s, String e) => Container(
        width: 18 * s,
        height: 18 * s,
        decoration: BoxDecoration(color: colorEstado(e), borderRadius: BorderRadius.circular(4 * s), border: Border.all(color: Colors.white54)),
      );

  Widget _filaEstado(double s) => SizedBox(
        height: 56 * s,
        child: Row(children: [
          Text('Iniciar sesión como: ', style: _txt(s)),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: estado,
              isDense: true,
              iconSize: 30 * s,
              style: _txt(s),
              items: [
                for (final e in estados.entries)
                  DropdownMenuItem(value: e.key, child: Row(mainAxisSize: MainAxisSize.min, children: [_punto(s, e.key), SizedBox(width: 8 * s), Text(e.value)])),
              ],
              selectedItemBuilder: (_) => [
                for (final e in estados.entries) Row(mainAxisSize: MainAxisSize.min, children: [_punto(s, e.key), SizedBox(width: 8 * s), Text(e.value)]),
              ],
              onChanged: (v) => setState(() => estado = v!),
            ),
          ),
        ]),
      );

  Widget _botonImagen(double s, String img, String texto, VoidCallback? f, double ancho) => Semantics(
        button: true,
        label: texto,
        child: GestureDetector(
          onTap: f,
          child: Opacity(opacity: f == null ? .55 : 1, child: Image.asset('assets/imagenes/$img.png', width: ancho * s, fit: BoxFit.contain)),
        ),
      );

  Widget _fondo(double s, String img) => Positioned.fill(
        child: Image.asset('assets/imagenes/$img.jpg',
            scale: 1 / s, fit: BoxFit.fill, centerSlice: Rect.fromLTRB(40 * s, 640 * s, 716 * s, 1000 * s)),
      );

  Widget _ventanaIniciar(double s, double alto) => Stack(clipBehavior: Clip.none, children: [
        _fondo(s, 'fondo_login'),
        // "¿No tienes una?" ya viene escrito en el fondo; aquí va el enlace
        Positioned(
          left: 0,
          right: 0,
          top: 606 * s,
          child: Center(child: _enlaceTexto(s, 'Entrar con Google (Gmail)', () {
            if (!ocupado) entrarGoogle();
          })),
        ),
        Positioned(
          left: 95 * s,
          right: 95 * s,
          top: 676 * s,
          child: Container(
            padding: EdgeInsets.fromLTRB(24 * s, 22 * s, 24 * s, 12 * s),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFD3DCE8))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _caja(s, usuario, 'Usuario', flecha: true, accion: TextInputAction.next),
              SizedBox(height: 18 * s),
              _caja(s, clave, 'Escribe tu contraseña', oculto: true, accion: TextInputAction.done, alEnviar: ocupado ? null : entrar),
              SizedBox(height: 14 * s),
              _filaEstado(s),
              _marca(s, 'Recordar mi cuenta', recordarme, (v) => recordarme = v),
              _marca(s, 'Recordar mi contraseña', recordarClave, (v) => recordarClave = v),
              _marca(s, 'Iniciar sesión automáticamente', auto, (v) => auto = v),
              Align(
                alignment: Alignment.centerLeft,
                child: _enlaceTexto(s, '¿Olvidaste la contraseña?', () => aviso(context, 'Pide al administrador que te la cambie.')),
              ),
            ]),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 1176 * s,
          child: Column(children: [
            _botonImagen(s, 'btn_iniciar_sesion', 'Iniciar sesión', ocupado ? null : entrar, 250),
            if (ocupado) Padding(padding: EdgeInsets.only(top: 6 * s), child: Text('Conectando...', style: _txt(s))),
          ]),
        ),
        Positioned(
          left: 24 * s,
          bottom: 22 * s,
          child: Row(children: [
            _enlaceTexto(s, 'Declaración de privacidad', () => aviso(context, 'Esta aplicación es de uso privado y familiar.')),
            Container(width: 1, height: 24 * s, color: const Color(0xFF9AA8B8)),
            _enlaceTexto(s, 'Estado del servidor', estadoServidor),
          ]),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final altoBarra = MediaQuery.of(context).viewPadding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: Color(0xFFD0EBF6),
            systemNavigationBarIconBrightness: Brightness.dark),
        child: Scaffold(
          backgroundColor: const Color(0xFFD0EBF6),
          body: Column(children: [
            Container(height: altoBarra, color: const Color(0xFFBBD4EA)),
            Expanded(
              child: SafeArea(
                top: false,
                child: LayoutBuilder(builder: (context, caja) {
                  final s = caja.maxWidth / 756; // medidas sobre el fondo de 756 x 1344
                  final minimo = 1344 * s;
                  final alto = caja.maxHeight > minimo ? caja.maxHeight : minimo;
                  return SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    child: SizedBox(width: caja.maxWidth, height: alto, child: _ventanaIniciar(s, alto)),
                  );
                }),
              ),
            ),
          ]),
        ),
    );
  }
}

Future<bool> confirmarSalida(BuildContext context, String nombre) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Salir del grupo?'),
        content: Text('Dejarás de recibir los mensajes del grupo con $nombre.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Salir')),
        ],
      ),
    ) ==
    true;

// ---------- Lista de contactos ----------
class Contactos extends StatefulWidget {
  const Contactos({super.key});
  @override
  State<Contactos> createState() => _Contactos();
}

class _Contactos extends State<Contactos> {
  List lista = [], conversaciones = []; // conversaciones de grupo
  String miMensaje = '', filtro = '';
  final cerrados = <String>{};
  bool conectadosArriba = true; // false: primero los desconectados
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (['message', 'read', 'presence', 'hello', 'group'].contains(e['type'])) cargar();
      if (e['type'] == 'hello') registrarPush(pedirPermiso: false); // reintenta al reconectar
    });
    cargar();
    registrarPush();
    sincronizarNoticias();
    escucharAvisosNoticias();
    nativo.setMethodCallHandler((l) async {
      if (l.method == 'abrirChat') abrirPendiente();
      if (l.method == 'botonLlamada') botonLlamada(l.arguments == true);
      if (l.method == 'pip') enPip.value = l.arguments == true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => abrirPendiente());
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => conectadosArriba = p.getBool('conectadosArriba') ?? true);
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  // Botón de los dos cuadritos: intercambia de lugar la lista de conectados y la de desconectados
  Future<void> invertirListas() async {
    setState(() => conectadosArriba = !conectadosArriba);
    try {
      (await SharedPreferences.getInstance()).setBool('conectadosArriba', conectadosArriba);
    } catch (_) {}
  }

  Future<void> cargar() async {
    Perdidas.iniciar();
    contarGrabaciones();
    cargarPerdidas();
    try {
      final me = await api('GET', 'me');
      final r = await api('GET', 'contacts');
      List g = conversaciones;
      try {
        g = await api('GET', 'groups') as List;
      } catch (_) {} // servidor sin actualizar
      if (mounted) {
        setState(() {
          lista = r;
          conversaciones = g;
          miEstado = me['status'];
          miMensaje = me['status_text'] ?? '';
          miAvatar = me['avatar'] ?? 0;
        });
      }
      anotarNombres(r as List);
      final familia = me['familia'] == true;
      if (familia != soyFamilia) {
        soyFamilia = familia;
        (await SharedPreferences.getInstance()).setBool('familia', familia);
        if (mounted) setState(() {});
      }
      final dueno = me['dueno'] == true;
      if (dueno != soyDueno) {
        soyDueno = dueno;
        (await SharedPreferences.getInstance()).setBool('dueno', dueno);
        if (dueno) {
          subirPendientes();
          contarGrabaciones();
        }
        if (mounted) setState(() {});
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
    detenerPresencia();
    reintento?.cancel();
    canal?.sink.close();
    borrarPush();
    cerrarGoogle();
    (await SharedPreferences.getInstance()).remove('token');
    if (mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const Entrar()), (_) => false);
    }
  }

  Future<void> estadoAvisos() async {
    aviso(context, 'Comprobando...');
    final informe = await registrarPush();
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Notificaciones'),
        content: SingleChildScrollView(child: SelectableText(informe)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }

  Future<void> elegirFoto(ImageSource origen) async {
    try {
      final x = await sinSonido(() => ImagePicker().pickImage(source: origen, maxWidth: 800, maxHeight: 800, imageQuality: 85));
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
        content: TextField(controller: c, maxLength: 120),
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
  int get sinLeer => [...lista, ...conversaciones].fold<int>(0, (a, c) => a + ((c['unread'] ?? 0) as int));

  int nGrab = 0;
  List perdidas = [];

  Future<void> cargarPerdidas() async {
    try {
      final r = await api('GET', 'perdidas') as List;
      await Perdidas.fusionar(r, leidas: false);
      if (mounted) setState(() => perdidas = r);
    } catch (_) {} // servidor sin actualizar
  }

  // Ventana con la lista de todas las llamadas perdidas
  Future<void> abrirPerdidas() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VentanaPerdidas([...lista])));
    cargarPerdidas();
  }

  Future<void> contarGrabaciones() async {
    if (!soyDueno) return;
    try {
      final t = await api('GET', 'grabaciones') as List;
      if (mounted) setState(() => nGrab = t.length);
    } catch (_) {}
  }

  // Al tocar la ventana emergente: abre ese chat; "atrás" vuelve a contactos
  Future<void> abrirPendiente() async {
    final String? u = await nativo.invokeMethod<String>('pendiente').catchError((_) => null);
    if (u == null) return;
    if (enLlamada) return; // nunca se abre un chat encima de una llamada
    await cargar();
    if (!mounted) return;
    for (final c in [...lista, ...conversaciones]) {
      if (c['username'] == u || c['display_name'] == u) {
        if (!enLlamada) Navigator.of(context).popUntil((r) => r.isFirst);
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
        cargar();
        return;
      }
    }
  }

  Future<void> abrirSinLeer() async {
    final c = [...lista, ...conversaciones].firstWhere((x) => ((x['unread'] ?? 0) as int) > 0, orElse: () => null);
    if (c == null) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
    cargar();
  }

  void pronto() => aviso(context, 'Esta función será agregada en versiones posteriores.');

  Future<void> abrirBlog() async {
    try {
      final ok = await launchUrl(Uri.parse('https://jctecnologia.xyz'), mode: LaunchMode.externalApplication);
      if (!ok && mounted) aviso(context, 'No se pudo abrir el navegador.');
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo abrir el navegador.');
    }
  }

  double k = 1; // escala única (ancho y alto por igual), nada se deforma

  static const _img = 'assets/imagenes/';
  static const _apps = MethodChannel('msn/apps');

  Widget en(double x, double y, double an, double al, Widget hijo) =>
      Positioned(left: x * k, top: y * k, width: an * k, height: al * k, child: hijo);

  // Abre la app si está instalada; si no, su página web
  Future<void> abrirApp(List<String> paquetes, String url) async {
    for (final p in paquetes) {
      try {
        if (await _apps.invokeMethod<bool>('abrir', p) == true) return;
      } catch (_) {}
    }
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && mounted) aviso(context, 'No se pudo abrir el navegador.');
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo abrir el navegador.');
    }
  }

  Future<void> salirDeGrupo(Map c) async {
    if (!await confirmarSalida(context, '${c['display_name']}')) return;
    try {
      await api('DELETE', 'groups/${c['username']}/members/$yo');
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // ---------- Diseño: todo se mide sobre fondo_moderno (672 x 1456) ----------
  static const _azulNombre = Color(0xFF07135A);
  static const _azulSel = Color(0xFF0A68F5);
  int pestana = 0; // 0 Contactos, 1 Chats, 2 Historias, 3 Más

  // "(n)" a la derecha de cada icono de la barra superior
  Widget cifra(Object n) => Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('($n)', maxLines: 1, style: TextStyle(fontSize: 23 * k, fontWeight: FontWeight.w700, color: _azulNombre)),
        ),
      );

  // Zona pulsable de una celda de la barra: el icono ya está en el fondo
  Widget celda(double izquierda, Widget hijo, VoidCallback? f) => InkWell(
        onTap: f,
        child: Padding(padding: EdgeInsets.only(left: izquierda * k, right: 3 * k), child: hijo),
      );

  Future<void> abrirBiblio() async {
    if (!soyDueno) return aviso(context, 'Las grabaciones solo están en la cuenta del dueño.');
    await abrirBiblioteca(context);
    contarGrabaciones();
  }

  Future<void> abrirMas() async {
    setState(() => pestana = 3);
    final v = await abrirMenuPlus(context, menuContactos, abajo: 165 * k);
    if (!mounted) return;
    setState(() => pestana = 0);
    if (v == 'foto') menuFoto();
    if (v == 'avisos') estadoAvisos();
    if (v == 'album') {
      if (soyFamilia) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const Album()));
      } else {
        aviso(context, 'El álbum es solo para la familia.');
      }
    }
    if (v == 'casa') Navigator.push(context, MaterialPageRoute(builder: (_) => const Funciones()));
    if (v == 'candado') {
      cambiarCandado().then((t) {
        if (mounted) aviso(context, t);
      });
    }
    if (v == 'salir') salir();
  }

  Future<void> tocarMenu(int i) async {
    if (i == 3) return abrirMas();
    setState(() => pestana = i);
    if (i == 2) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const PantallaHistorias()));
      if (mounted) setState(() => pestana = 0);
    }
  }

  Widget img(String n, {BoxFit fit = BoxFit.contain}) => Image.asset('$_img$n', fit: fit, filterQuality: FilterQuality.medium);

  static String _clave(String estado) => const {'available', 'away', 'busy'}.contains(estado) ? estado : 'offline';

  // Mi foto redonda con la bolita de mi estado
  Widget foto() => GestureDetector(
        onTap: menuFoto,
        child: LayoutBuilder(builder: (_, c) => Center(child: Avatar(yo, miAvatar, c.biggest.shortestSide, miEstado))),
      );

  Widget flecha(double lado) => SizedBox(width: lado * k, height: lado * k, child: img('ui_flecha.png'));

  // Nombre, estado y mensaje personal
  Widget datos() => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        PopupMenuButton<String>(
          padding: EdgeInsets.zero,
          onSelected: (v) async {
            try {
              await olvidarAutoAusente();
              await api('PUT', 'me', {'status': v});
              actividad();
              cargar();
            } catch (e) {
              if (mounted) aviso(context, e);
            }
          },
          itemBuilder: (_) => [for (final s in estados.entries) PopupMenuItem(value: s.key, child: Text(s.value))],
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Text(miNombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 35 * k, fontWeight: FontWeight.bold, color: _azulNombre)),
            ),
            Text('  (${estados[miEstado] ?? ''})', maxLines: 1, style: TextStyle(fontSize: 24 * k, color: _azulNombre)),
            SizedBox(width: 12 * k),
            flecha(17),
          ]),
        ),
        SizedBox(height: 8 * k),
        InkWell(
          onTap: editarMensaje,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Text(miMensaje.isEmpty ? '<Escribe un mensaje personal>' : miMensaje,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 26 * k, fontWeight: FontWeight.w600, color: _azulNombre)),
            ),
            SizedBox(width: 12 * k),
            flecha(17),
          ]),
        ),
      ]);

  // Barra lateral: los iconos ya están en el fondo, aquí solo se pulsan
  List<Widget> lateral() {
    final apps = <(String, double, VoidCallback)>[
      ('WhatsApp', 551, () => abrirApp(['com.whatsapp', 'com.whatsapp.w4b'], 'https://web.whatsapp.com')),
      ('Facebook', 630, () => abrirApp(['com.facebook.katana', 'com.facebook.lite'], 'https://www.facebook.com')),
      ('Instagram', 707, () => abrirApp(['com.instagram.android', 'com.instagram.lite'], 'https://www.instagram.com')),
      ('YouTube', 782, () => abrirApp(['com.google.android.youtube'], 'https://www.youtube.com')),
      ('ChatGPT', 855, () => abrirApp(['com.openai.chatgpt'], 'https://chatgpt.com')),
      ('Gmail', 929, () => abrirApp(['com.google.android.gm'], 'https://mail.google.com')),
      ('Claude', 1004, () => abrirApp(['com.anthropic.claude'], 'https://claude.ai')),
      ('Noticias', 1080, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Noticias()))),
    ];
    return [
      for (final (nombre, y, f) in apps)
        en(9, y - 36, 68, 72, Semantics(button: true, label: nombre, child: InkWell(borderRadius: BorderRadius.circular(14 * k), onTap: f))),
    ];
  }

  Widget grupo(String id, String titulo, String icono, List items) {
    final abierto = !cerrados.contains(id);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: () => setState(() => abierto ? cerrados.add(id) : cerrados.remove(id)),
        child: Container(
          width: double.infinity,
          height: 60 * k,
          // Azul translúcido con degradado, igual en los tres títulos
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCCD9EDFF), Color(0xD9C2DEFC)]),
            borderRadius: BorderRadius.circular(9 * k),
            border: Border(top: BorderSide(color: const Color(0xE6FFFFFF), width: 1.5 * k)),
          ),
          child: Row(children: [
            SizedBox(width: 20 * k),
            RotatedBox(quarterTurns: abierto ? 0 : 3, child: flecha(22)),
            SizedBox(width: 16 * k),
            SizedBox(width: 42 * k, height: 34 * k, child: img(icono)),
            SizedBox(width: 12 * k),
            Expanded(
              child: Text('$titulo ( ${items.length} )',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 25 * k, fontWeight: FontWeight.bold, color: _azulNombre)),
            ),
          ]),
        ),
      ),
      if (abierto) for (final c in items) fila(c),
    ]);
  }

  Widget fila(Map c) {
    final estado = _clave('${c['status']}');
    final esGrupo = c['group'] == true, casa = c['username'] == 'casa_nas';
    final off = !esGrupo && !casa && estado == 'offline';
    final msg = '${c['status_text'] ?? ''}';
    final n = (c['unread'] ?? 0) as int;
    final icono = esGrupo ? 'ui_grupo.png' : casa ? 'ui_casa.png' : off ? 'ui_off.png' : 'ui_persona_$estado.png';
    return InkWell(
      onLongPress: esGrupo ? () => salirDeGrupo(c) : null,
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Chat(c)));
        cargar();
      },
      child: SizedBox(
        height: 62 * k,
        child: Row(children: [
          SizedBox(width: 38 * k),
          SizedBox(width: 62 * k, height: 46 * k, child: img(icono)),
          SizedBox(width: 20 * k),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '${c['display_name']}',
                    style: TextStyle(
                        color: off ? const Color(0xFF5B6B85) : const Color(0xFF050B2B),
                        fontWeight: casa || n > 0 ? FontWeight.bold : FontWeight.w400)),
                if (msg.isNotEmpty) TextSpan(text: ' - $msg', style: const TextStyle(color: Color(0xFF56698F))),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 27 * k),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: silencios,
            builder: (_, __, ___) => estaSilenciado(c['username'])
                ? Icon(Icons.notifications_off, size: 28 * k, color: const Color(0xFF5B6B85))
                : const SizedBox(),
          ),
          if (n > 0) Text('($n)', style: TextStyle(fontSize: 28 * k, fontWeight: FontWeight.bold, color: _azulNombre)),
          SizedBox(width: 18 * k),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool coincide(dynamic c) => '${c['display_name']}'.toLowerCase().contains(filtro.toLowerCase());
    final visibles = lista.where(coincide).toList();
    final conectados = visibles.where((c) => c['status'] != 'offline' || c['username'] == 'casa_nas').toList();
    final desconectados = visibles.where((c) => !conectados.contains(c)).toList();
    final grupos = conversaciones.where(coincide).toList();
    final todos = [...grupos, ...visibles];
    bool pendiente(dynamic c) => ((c['unread'] ?? 0) as int) > 0;
    final on = grupo('on', 'Conectados', 'ui_punto_available.png', conectados);
    final off = grupo('off', 'No conectados', 'ui_off.png', desconectados);
    final listas = pestana == 1
        ? [
            grupo('sinleer', 'Sin leer', 'ui_grupo.png', todos.where(pendiente).toList()),
            grupo('chats', 'Todos los chats', 'ui_persona_available.png', todos.where((c) => !pendiente(c)).toList()),
          ]
        : [
            if (grupos.isNotEmpty) grupo('grupos', 'Conversaciones de grupo', 'ui_grupo.png', grupos),
            if (conectadosArriba) ...[on, off] else ...[off, on],
          ];
    final mq = MediaQuery.of(context);
    // Con botones de navegación, el dibujo queda por encima de ellos
    final abajo = mq.viewPadding.bottom > 30 ? mq.viewPadding.bottom : 0.0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent, systemNavigationBarColor: const Color(0xFFD3EAFF), systemNavigationBarIconBrightness: Brightness.dark),
      child: Scaffold(
        backgroundColor: const Color(0xFFD3EAFF),
        resizeToAvoidBottomInset: false, // el teclado tapa el fondo, no lo aplasta
        body: MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.noScaling),
          child: LayoutBuilder(builder: (_, caja) {
            final alto = caja.maxHeight - abajo;
            // Una sola escala para ancho y alto: nada se deforma
            k = caja.maxWidth / 672 < alto / 1456 ? caja.maxWidth / 672 : alto / 1456;
            final teclado = mq.viewInsets.bottom - (caja.maxHeight - 1150 * k);
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 672 * k,
                height: 1456 * k,
                child: Stack(children: [
                  Positioned.fill(child: img('fondo_moderno.jpg', fit: BoxFit.fill)),
                  en(24, 183, 130, 128, foto()),
                  en(186, 196, 330, 110, datos()),
                  // Barra superior: mensajes, grabaciones, perdidas, calendario y Gmail
                  en(8, 336, 134, 64, celda(74, cifra(sinLeer), abrirSinLeer)),
                  en(142, 336, 133, 64, celda(82, soyDueno ? cifra(nGrab) : const SizedBox(), abrirBiblio)),
                  en(275, 336, 133, 64, celda(73, ValueListenableBuilder<int>(valueListenable: Perdidas.nuevas, builder: (_, n, __) => cifra(n)), abrirPerdidas)),
                  en(408, 336, 129, 64, IconoRecordatorios((n) => Padding(padding: EdgeInsets.only(left: 68 * k), child: cifra(n)))),
                  en(537, 336, 128, 64,
                      IconoGmail(() => abrirApp(['com.google.android.gm'], 'https://mail.google.com'),
                          (n) => Padding(padding: EdgeInsets.only(left: 64 * k), child: cifra(n ?? '?')))),
                  en(84, 427, 425, 52, TextField(
                    onChanged: (v) => setState(() => filtro = v),
                    textAlignVertical: TextAlignVertical.center,
                    expands: true,
                    maxLines: null,
                    style: TextStyle(fontSize: 26 * k, color: _azulNombre),
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: 'Buscar contacto...',
                      hintStyle: TextStyle(color: Color(0xFF66789C)),
                    ),
                  )),
                  en(540, 423, 66, 62, Semantics(
                    button: true,
                    label: 'Amigos y añadir amigos',
                    child: InkWell(customBorder: const CircleBorder(), onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => const Invitaciones()));
                      cargar();
                    }),
                  )),
                  en(608, 423, 56, 62, Tooltip(message: 'Cambiar el orden de las listas', child: InkWell(customBorder: const CircleBorder(), onTap: invertirListas))),
                  ...lateral(),
                  Positioned(
                    left: 89 * k,
                    width: 576 * k,
                    top: 500 * k,
                    height: 654 * k,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18 * k),
                      child: RefreshIndicator(
                        onRefresh: cargar,
                        child: ListView(
                            padding: EdgeInsets.only(bottom: teclado > 0 ? teclado : 0),
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: listas),
                      ),
                    ),
                  ),
                  en(10, 1172, 652, 108, Semantics(button: true, label: 'Ir a jctecnologia.xyz', child: InkWell(onTap: abrirBlog))),
                  // Menú inferior: el seleccionado se pinta de azul y lleva su barra
                  for (final (i, cx) in const [(0, 84.0), (1, 253.0), (2, 420.0), (3, 587.0)]) ...[
                    if (pestana == i) ...[
                      en(cx - 62, 1302, 124, 90, IgnorePointer(child: img('ui_menu$i.png', fit: BoxFit.fill))),
                      en(cx - 62, 1395, 124, 6,
                          DecoratedBox(decoration: BoxDecoration(color: _azulSel, borderRadius: BorderRadius.circular(3 * k)))),
                    ],
                    en(cx - 75, 1300, 150, 106, InkWell(borderRadius: BorderRadius.circular(16 * k), onTap: () => tocarMenu(i))),
                  ],
                ]),
              ),
            );
          }),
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
  final textoScroll = ScrollController();
  late Map contacto = widget.contacto;
  List mensajes = [];
  bool escribiendo = false, enviando = false, subiendo = false, emojis = false, fuentes = false;
  Map? pend; // archivo elegido, pendiente de enviar
  Timer? apagar;
  DateTime ultimoAviso = DateTime(2000);
  StreamSubscription? sub;
  AppLifecycleListener? alVolver;
  String get otro => contacto['username'];
  bool get esGrupo => otro.startsWith('~');
  // Las demás personas de la conversación de grupo
  List<Map> get miembros => ((contacto['members'] ?? []) as List).cast<Map>();
  String quienEscribe = '';
  Map? respondiendo; // mensaje al que se está respondiendo
  Map? editando; // mensaje propio que se está editando
  bool puedeEscribir = false, tuvoFoco = false;
  late final FocusNode foco = FocusNode(canRequestFocus: false)
    ..addListener(() {
      if (foco.hasFocus) {
        tuvoFoco = true;
      } else if (tuvoFoco && mounted) {
        tuvoFoco = false;
        setState(() => puedeEscribir = false);
      }
    });
  int temporal = 0; // segundos que duran los mensajes nuevos (0 = no caducan)

  Future<void> cargarTemporal() async {
    try {
      final r = await api('GET', 'temporales/$otro');
      if (mounted) setState(() => temporal = r['segundos'] ?? 0);
    } catch (_) {} // servidor sin actualizar o contacto bloqueado
  }

  Future<void> menuTemporales() async {
    await cargarTemporal();
    if (!mounted) return;
    final s = await elegirDuracion(context, 'Mensajes temporales', inicial: temporal, apagar: true);
    if (s == null || s == temporal) return;
    try {
      await api('PUT', 'temporales/$otro', {'segundos': s});
      if (mounted) setState(() => temporal = s);
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // Solo cuenta como leído si la app está en pantalla
  bool get aLaVista {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == null || s == AppLifecycleState.resumed;
  }

  double salto = 0;
  Timer? temblor;
  final locales = <Map>[];

  // ---------- Guiños ----------
  Guino? guinoActivo;
  int _serieGuino = 0;
  Timer? guinoTimer;
  DateTime ultimoGuino = DateTime(2000);
  final _guinosVistos = <String>{};
  final _animados = <String>{};
  String vozGrab = 'normal';
  bool _guinosListo = false;

  bool _guinoIniciado = false;

  void reproducirGuino(Guino g) {
    final serie = ++_serieGuino;
    guinoTimer?.cancel();
    detenerSonidoGuino();
    _guinoIniciado = false;
    setState(() => guinoActivo = g);
    // Si por algo la animación no llega a arrancar, el sonido y el cierre se activan igualmente
    guinoTimer = Timer(const Duration(seconds: 2), () => iniciarGuino(serie));
  }

  // Empieza el sonido y programa el cierre cuando ya se ve el primer fotograma
  void iniciarGuino(int serie) {
    final g = guinoActivo;
    if (!mounted || g == null || serie != _serieGuino || _guinoIniciado) return;
    _guinoIniciado = true;
    guinoTimer?.cancel();
    sonarGuino(g);
    guinoTimer = Timer(Duration(milliseconds: g.ms + 800), () {
      if (mounted && serie == _serieGuino) cerrarGuino();
    });
  }

  void cerrarGuino() {
    guinoTimer?.cancel();
    detenerSonidoGuino();
    if (mounted) setState(() => guinoActivo = null);
  }

  // ---------- Invitar ----------
  Future<void> invitar() async {
    if (grabando) {
      aviso(context, 'Envía o cancela la nota de voz antes de invitar a alguien.');
      return;
    }
    actividad();
    final excluir = esGrupo ? {for (final x in miembros) '${x['username']}'} : {otro};
    final cs = await elegirInvitados(context, excluir);
    if (cs == null || cs.isEmpty || !mounted) return;
    try {
      if (esGrupo) {
        dynamic g;
        for (final c in cs) {
          g = await api('POST', 'groups/$otro/members', {'username': c['username']});
        }
        if (!mounted) return;
        setState(() => contacto = Map<String, dynamic>.from(g));
        cargar();
      } else {
        // Al invitar desde un chat de dos se abre la conversación de grupo
        final g = await api('POST', 'groups', {'members': [otro, for (final c in cs) c['username']]});
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Chat(Map<String, dynamic>.from(g))));
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> salirGrupo() async {
    if (!await confirmarSalida(context, '${contacto['display_name']}')) return;
    try {
      await api('DELETE', 'groups/$otro/members/$yo');
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // Pulsación larga sobre una foto del grupo
  Future<void> opcionesMiembro(Map c) async {
    final creador = contacto['creator'] == yo;
    final quien = await showDialog<String>(
      context: context,
      builder: (d) => SimpleDialog(title: Text('${c['display_name']}'), children: [
        if (creador) SimpleDialogOption(onPressed: () => Navigator.pop(d, '${c['username']}'), child: const Text('Quitar de la conversación')),
        SimpleDialogOption(onPressed: () => Navigator.pop(d, yo), child: const Text('Salir yo de la conversación')),
        SimpleDialogOption(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
      ]),
    );
    if (quien == null || !mounted) return;
    try {
      // Al salir, el aviso del servidor cierra esta ventana
      await api('DELETE', 'groups/$otro/members/$quien');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> elegirGuino() async {
    if (grabando) {
      aviso(context, 'Envía o cancela la nota de voz antes de enviar un guiño.');
      return;
    }
    actividad();
    FocusManager.instance.primaryFocus?.unfocus(); // que no salte el teclado al cerrar la ventana
    final g = await showDialog<Guino>(context: context, builder: (_) => const SelectorGuinos());
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (g == null) return;
    if (DateTime.now().difference(ultimoGuino).inSeconds < 3) {
      aviso(context, 'Espera unos segundos para enviar otro guiño.');
      return;
    }
    ultimoGuino = DateTime.now();
    reproducirGuino(g);
    try {
      await api('POST', 'messages/$otro', {'text': g.texto});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // Reproduce los guiños recibidos que aún no se han visto
  void revisarGuinos() {
    if (!aLaVista) return;
    final primera = !_guinosListo;
    _guinosListo = true;
    final ahora = DateTime.now().millisecondsSinceEpoch;
    Guino? nuevo;
    for (final m in mensajes) {
      if (m is! Map || (esGrupo ? m['from'] == yo : m['from'] != otro) || m['file'] != null) continue;
      final g = guinoDeTexto('${m['text'] ?? ''}');
      if (g == null) continue;
      if (!_guinosVistos.add('${m['id'] ?? m['created_at']}')) continue;
      // Al abrir el chat solo suenan los no leídos de los últimos 10 minutos
      final reciente = !primera || ahora - (m['created_at'] as int) < 10 * 60 * 1000;
      if (m['read_at'] == null && reciente) nuevo = g;
    }
    if (nuevo != null) reproducirGuino(nuevo);
    // Animación por palabras: solo mensajes nuevos, propios o recibidos
    for (final x in mensajes) {
      if (x is! Map || !_animados.add('${x['id'] ?? x['created_at']}') || primera) continue;
      if (x['file'] == null && x['from'] != yo && (divertido.p.getBool('lector') ?? false)) leer('${x['text'] ?? ''}');
      if (x['file'] != null && '${x['file']['name']}'.endsWith('.guino') && x['from'] != yo && ahora - (x['created_at'] as int) < 60 * 1000) {
        verGuinoPropio(context, x['file'] as Map);
      }
      if (x['file'] == null && ahora - (x['created_at'] as int) < 60 * 1000) animarTexto(context, '${x['text'] ?? ''}');
    }
  }

  Widget guinoEnChat(Guino g) => InkWell(
        onTap: () => reproducirGuino(g),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(g.miniatura, width: 40, height: 40, fit: BoxFit.contain),
          const SizedBox(width: 8),
          Flexible(child: Text('Guiño: ${g.nombre}', style: const TextStyle(fontSize: 15, color: azul, fontStyle: FontStyle.italic))),
          const SizedBox(width: 6),
          const Icon(Icons.play_circle_outline, size: 18, color: azul),
        ]),
      );

  void anotar(String t) {
    if (mounted) setState(() => locales.add({'sistema': true, 'text': t, 'created_at': DateTime.now().millisecondsSinceEpoch}));
  }

  // La ventana tiembla unos instantes (zumbido)
  void temblar([int desdeMs = 0]) {
    temblor?.cancel();
    var n = desdeMs ~/ 40;
    temblor?.cancel();
    temblor = Timer.periodic(const Duration(milliseconds: 40), (t) {
      n++;
      if (n > 20 || !mounted) {
        t.cancel();
        if (mounted) setState(() => salto = 0);
        return;
      }
      setState(() => salto = (n.isEven ? 1 : -1) * 14.0 * (1 - n / 20));
    });
  }

  void zumbar() {
    actividad();
    canal?.sink.add(jsonEncode({'type': 'buzz', 'to': otro}));
    sonarZumbido().then((ms) => temblar(ms));
    anotar('Has enviado un zumbido.');
  }

  void recibirZumbido([Object? de]) {
    arranqueZumbido.then((ms) {
      if (mounted) temblar(ms);
    });
    anotar('${de ?? contacto['display_name']} te ha enviado un zumbido.');
  }

  @override
  void initState() {
    super.initState();
    scroll.addListener(mostrarFecha);
    sub = eventos.stream.listen((e) {
      final grupoEv = e['group'];
      // ¿Es de esta conversación? (en un chat de dos no se mezcla lo de los grupos)
      bool deAqui() => esGrupo ? grupoEv == otro : grupoEv == null && e['from'] == otro;
      if (e['type'] == 'typing' && deAqui()) {
        setState(() {
          escribiendo = true;
          quienEscribe = '${e['from_name'] ?? contacto['display_name']}';
        });
        apagar?.cancel();
        apagar = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => escribiendo = false);
        });
      } else if (e['type'] == 'presence') {
        final u = e['user']['username'];
        if (u == otro) {
          setState(() => contacto = {...contacto, ...(e['user'] as Map)});
        } else if (u == yo) {
          setState(() {});
        } else if (esGrupo && miembros.any((x) => x['username'] == u)) {
          setState(() {
            final l = [for (final x in miembros) x['username'] == u ? {...x, ...(e['user'] as Map)} : x];
            contacto = {...contacto, 'members': l, 'status': l.any((x) => x['status'] != 'offline') ? 'available' : 'offline'};
          });
        }
      } else if (e['type'] == 'group') {
        if (e['id'] == otro) {
          if (e['removed'] == true) {
            Navigator.of(context).popUntil((r) => r.isFirst);
          } else {
            setState(() => contacto = Map<String, dynamic>.from(e['group']));
          }
        } else if (e['added_by'] != null) {
          anotar('${e['added_by']} te ha añadido a un grupo. Lo tienes en la lista de contactos.');
        }
      } else if (e['type'] == 'buzz' && (deAqui() || (!esGrupo && e['from'] == null))) {
        recibirZumbido(e['from_name']);
      } else if (e['type'] == 'transcripcion_error') {
        if (transcribiendo.remove(e['id'])) {
          setState(() {});
          aviso(context, 'No se pudo pasar a texto: ${e['error'] ?? 'el transcriptor del NAS no respondió'}');
        }
      } else if (e['type'] == 'hello' || e['type'] == 'read' || e['type'] == 'message_update') {
        if (e['type'] == 'hello') transcribiendo.clear(); // tras reconectar se puede volver a pedir
        cargar();
      } else if (e['type'] == 'message' && (esGrupo ? e['message']['group'] == otro : e['message']['group'] == null && e['message']['from'] == otro)) {
        cargar();
      }
    });
    alVolver = AppLifecycleListener(onResume: cargar);
    chatsAbiertos.add(otro);
    EstiloTexto.cargar().then((_) {
      if (mounted) setState(() {});
    });
    cargar();
  }

  @override
  void dispose() {
    foco.dispose();
    textoScroll.dispose();
    sub?.cancel();
    alVolver?.dispose();
    chatsAbiertos.remove(otro);
    apagar?.cancel();
    temblor?.cancel();
    guinoTimer?.cancel();
    detenerSonidoGuino();
    consulta.dispose();
    scroll.dispose();
    relojGrab?.cancel();
    relojVoz?.cancel();
    relojAnuncio?.cancel();
    relojFecha?.cancel();
    fechaVista.dispose();
    if (dictando) {
      dictando = false;
      voz.cancel();
    }
    final g = _grab;
    if (g != null) g.cancel().catchError((_) {}).whenComplete(() => g.dispose().catchError((_) {}));
    super.dispose();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'messages/$otro?limit=200');
      if (!mounted) return;
      setState(() => mensajes = r);
      cargarTemporal();
      revisarGuinos();
      if (aLaVista) await api('POST', 'messages/$otro/read');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> enviar() async {
    if (dictando) return anunciar('Transcribiendo… aún no puedes enviar', fijo: true);
    if (grabando) {
      await enviarNota();
      return;
    }
    actividad();
    final t = texto.text.trim();
    if (enviando || subiendo || (t.isEmpty && pend == null)) return;
    enviando = true;
    try {
      if (editando != null) {
        await api('PUT', 'msg/${editando!['id']}', {'text': t});
        editando = null;
      } else if (pend != null) {
        setState(() => subiendo = true);
        await subirArchivo('POST', 'messages/$otro', pend!['path'], pend!['name'],
            {'text': t, if (respondiendo != null) 'reply_to': '${respondiendo!['id']}'});
        pend = null;
      } else {
        await api('POST', 'messages/$otro', {'text': t, if (respondiendo != null) 'reply_to': respondiendo!['id']});
      }
      respondiendo = null;
      texto.clear();
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    enviando = false;
    if (mounted) setState(() => subiendo = false);
  }

  // ---------- Escritura a mano ----------
  Future<void> abrirDibujo() async {
    if (grabando || subiendo) return;
    actividad();
    if (pend != null) {
      aviso(context, 'Ya tienes un archivo adjunto. Envíalo o quítalo antes de dibujar.');
      return;
    }
    final ruta = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const PantallaDibujo()));
    if (ruta == null || !mounted) return;
    final tamano = await File(ruta).length();
    if (!mounted) return;
    setState(() => pend = {'path': ruta, 'name': ruta.split('/').last, 'size': tamano, 'kind': 'image'});
    await enviar(); // "Enviar dibujo al chat": se manda ya (si hay texto escrito, va como comentario)
  }

  // ---------- Notas de voz ----------
  AudioRecorder? _grab;
  AudioRecorder get grabador => _grab ??= AudioRecorder();
  bool grabando = false, iniciando = false, parpadeo = true;
  int segundosGrab = 0;
  DateTime inicioGrab = DateTime.now();
  Timer? relojGrab;

  Future<void> iniciarGrabacion() async {
    if (grabando || iniciando || enviando || subiendo || dictando) return;
    actividad();
    if (pend != null) {
      aviso(context, 'Quita el archivo adjunto antes de grabar una nota de voz.');
      return;
    }
    iniciando = true;
    try {
      final permiso = await sinSonido(() => grabador.hasPermission());
      if (!permiso) {
        if (mounted) aviso(context, 'Necesito el permiso del micrófono para grabar.');
        return;
      }
      final dir = Directory('${Directory.systemTemp.path}/msn');
      await dir.create(recursive: true);
      vozGrab = vozElegida;
      final normal = vozGrab == 'normal';
      // Para cambiar la voz hace falta el audio sin comprimir (WAV)
      final ruta = '${dir.path}/nota_de_voz_${DateTime.now().millisecondsSinceEpoch}.${normal ? 'm4a' : 'wav'}';
      await grabador.start(
          normal
              ? const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, numChannels: 1)
              : const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
          path: ruta);
      if (!normal && mounted) aviso(context, 'Grabando con voz: ${voces[vozGrab]}');
      inicioGrab = DateTime.now();
      relojGrab?.cancel();
      relojGrab = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        setState(() {
          segundosGrab = DateTime.now().difference(inicioGrab).inSeconds;
          parpadeo = !parpadeo;
        });
      });
      if (mounted) {
        setState(() {
          grabando = true;
          segundosGrab = 0;
          parpadeo = true;
          emojis = false;
        });
      }
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo empezar a grabar: $e');
    } finally {
      iniciando = false;
    }
  }

  Future<void> cancelarGrabacion() async {
    relojGrab?.cancel();
    try {
      await grabador.cancel();
    } catch (_) {}
    if (mounted) setState(() => grabando = false);
  }

  Future<void> enviarNota() async {
    if (enviando || subiendo) return;
    enviando = true;
    relojGrab?.cancel();
    String? ruta;
    try {
      ruta = await grabador.stop();
      if (mounted) setState(() => grabando = false);
      if (ruta == null) throw 'No se pudo guardar la nota de voz.';
      if (DateTime.now().difference(inicioGrab).inMilliseconds < 800) {
        try {
          await File(ruta).delete();
        } catch (_) {}
        if (mounted) aviso(context, 'La nota de voz es demasiado corta.');
      } else {
        if (mounted) setState(() => subiendo = true);
        if (vozGrab != 'normal') await cambiarVoz(ruta, vozGrab);
        await subirArchivo('POST', 'messages/$otro', ruta, 'nota_de_voz.${ruta.split('.').last}', {'text': ''});
        try {
          await File(ruta).delete();
        } catch (_) {}
        await cargar();
      }
    } catch (e) {
      if (mounted) {
        setState(() => grabando = false);
        aviso(context, e);
      }
      // Si falló la subida, la nota queda adjunta para reintentar con Enviar
      if (ruta != null && await File(ruta).exists()) {
        final tamano = await File(ruta).length();
        if (mounted) setState(() => pend = {'path': ruta, 'name': 'nota_de_voz.${ruta!.split('.').last}', 'size': tamano, 'kind': 'file'});
      }
    }
    enviando = false;
    if (mounted) setState(() => subiendo = false);
  }

  Future<void> adjuntar(FileType tipo) async {
    try {
      final r = await sinSonido(() => FilePicker.platform.pickFiles(type: tipo));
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

  Future<void> camara(bool video) async {
    try {
      final x = await sinSonido(() => video
          ? ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: const Duration(minutes: 3))
          : ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1920, maxHeight: 1920, imageQuality: 85));
      if (x == null) return;
      final n = await x.length();
      if (!mounted) return;
      if (n > maxMb * 1024 * 1024) {
        aviso(context, 'El archivo supera los $maxMb MB. Graba un vídeo más corto.');
        return;
      }
      setState(() => pend = {'path': x.path, 'name': x.name, 'size': n, 'kind': video ? 'video' : 'image'});
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  void menuAdjuntar() => hojaWlm(
        context,
        titulo: 'Compartir / Enviar archivo',
        imagenTitulo: 'tit_compartir',
        colorTitulo: const Color(0xFF135A99),
        filas: (hoja) => [
          FilaHoja('ic_fotos_videos', 'Fotos y vídeos', () {
            Navigator.pop(hoja);
            adjuntar(FileType.media);
          }),
          FilaHoja('ic_tomar_foto', 'Tomar foto', () {
            Navigator.pop(hoja);
            camara(false);
          }),
          FilaHoja('ic_grabar_video', 'Grabar vídeo', () {
            Navigator.pop(hoja);
            camara(true);
          }),
          FilaHoja('ic_fotos_videos', 'GIFs y stickers', () {
            Navigator.pop(hoja);
            abrirGifs();
          }),
          FilaHoja('ic_documento', 'Documento o archivo', () {
            Navigator.pop(hoja);
            adjuntar(FileType.any);
          }, ultima: true),
        ],
      );

  // ---------- GIFs y stickers ----------
  Future<void> abrirGifs() async {
    if (grabando || subiendo || enviando) return;
    actividad();
    final g = await Navigator.push<Map<String, String>>(context, MaterialPageRoute(builder: (_) => const PantallaGifs()));
    if (g == null || !mounted) return;
    setState(() => subiendo = true);
    try {
      await subirArchivo('POST', 'messages/$otro', g['path']!, g['name']!,
          {'text': '', if (respondiendo != null) 'reply_to': '${respondiendo!['id']}'});
      respondiendo = null;
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => subiendo = false);
  }

  Future<void> abrirArchivo(Map f) async {
    aviso(context, 'Abriendo ${f['name']}...');
    try {
      final ruta = await bajar(f);
      final r = await sinSonido(() => OpenFilex.open(ruta));
      if (mounted && r.type != ResultType.done) aviso(context, 'No hay ninguna app para abrir este archivo.');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Widget imagen(Map f) => '${f['name']}'.toLowerCase().endsWith('.gif')
      ? GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Visor(f))),
          child: GifAnimado('https://$host${f['url']}',
              headers: {'Authorization': 'Bearer $token'}, width: '${f['name']}'.startsWith('sticker_') ? 130 : 220),
        )
      : GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Visor(f))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            'https://$host${f['url']}',
            headers: {'Authorization': 'Bearer $token'},
            width: '${f['name']}'.startsWith('sticker_') ? 130 : 220,
            cacheWidth: '${f['name']}'.startsWith('sticker_') ? 390 : 660,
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

  Widget cuerpo(Map m, bool mio, [Widget? pie]) {
    const color = Colors.black;
    final estilo = EstiloTexto.aplicar(const TextStyle(fontSize: 16)).copyWith(color: color);
    final f = m['file'];
    final t = '${m['text'] ?? ''}';
    if (m['poll'] is Map) return encuestaVista(m);
    if (m['location'] is Map) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: estilo), tarjetaUbicacion(m)]);
    }
    final gu = f == null ? guinoDeTexto(t) : null;
    if (gu != null) return guinoEnChat(gu);
    if (f == null) {
      final url = primerEnlace(t);
      final globo = Text(t, style: estilo);
      if (url == null) return globo;
      return Column(crossAxisAlignment: mio ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        globo,
        PrevEnlace(url, key: ValueKey('pe-${m['id']}-$url')),
      ]);
    }
    Widget adj;
    if (m['type'] == 'image') {
      adj = '${f['name']}'.startsWith('dibujo_') ? DibujoChat(f) : imagen(f);
    } else if (m['type'] == 'video') {
      adj = miniaturaVideo(f);
    } else if (m['type'] == 'audio' || '${f['name']}'.startsWith('nota_de_voz')) {
      adj = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        NotaVoz(f, fecha: m['created_at'] as int?, mio: mio, pie: pie, key: ValueKey('nota-${m['id'] ?? f['url']}')),
        textoDeVoz(m),
      ]);
    } else {
      final pdf = '${f['name']}'.toLowerCase().endsWith('.pdf');
      adj = InkWell(
        onTap: () => abrirArchivo(f),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          pdf ? Image.asset('assets/imagenes/g_pdf.png', width: 34) : const Icon(Icons.insert_drive_file, color: azul, size: 36),
          const SizedBox(width: 8),
          Flexible(child: Text('${f['name']}\n${tam(f['size'])}', style: const TextStyle(fontSize: 14, color: color))),
          const SizedBox(width: 10),
          Image.asset('assets/imagenes/g_descargar.png', width: 26),
        ]),
      );
    }
    if (t.isEmpty) return adj;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [adj, const SizedBox(height: 4), Text(t, style: estilo)]);
  }

  final transcribiendo = <int>{};

  // Debajo de cada nota de voz: el texto, o el botón para pedirlo
  Widget textoDeVoz(Map m) {
    final int? id = m['id'];
    if (id == null) return const SizedBox();
    if (m['transcript'] != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text('📝 ${m['transcript']}', style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Color(0xFF333333))),
      );
    }
    final espera = transcribiendo.contains(id);
    return TextButton(
      onPressed: espera ? null : () => pedirTexto(id),
      child: Text(espera ? 'Pasando a texto…' : '📝 Pasar a texto'),
    );
  }

  Future<void> pedirTexto(int id) async {
    setState(() => transcribiendo.add(id));
    try {
      await api('POST', 'msg/$id/transcribir');
      await cargar();
    } catch (e) {
      if (mounted) {
        setState(() => transcribiendo.remove(id));
        aviso(context, e);
      }
    }
  }

  Widget linea(Map m) {
    if (m['sistema'] == true) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        child: Center(child: Text('${m['text']}', style: const TextStyle(color: Color(0xFF6B6B6B), fontSize: 13, fontStyle: FontStyle.italic))),
      );
    }
    final t = '${m['text'] ?? ''}';
    if (t == '📞 Llamada perdida' || t == '📹 Videollamada perdida') {
      final d = DateTime.fromMillisecondsSinceEpoch(m['created_at']);
      final entrante = m['from'] != yo;
      return Column(children: [
        linea({'sistema': true, 'text': '$t ${entrante ? 'de ${contacto['display_name']}' : '(no contestada)'} · ${d.day}/${d.month} ${d.hour}:${d.minute.toString().padLeft(2, '0')}'}),
        if (entrante) TextButton(onPressed: () => llamarA(t.startsWith('📹')), child: const Text('Devolver llamada')),
      ]);
    }
    if (m['type'] == 'system') return linea({'sistema': true, 'text': m['text']});
    final mio = m['from'] == yo;
    final borrado = m['deleted'] == true;
    final h = DateTime.fromMillisecondsSinceEpoch(m['created_at']);
    final hora = '${h.day}/${h.month} ${h.hour}:${h.minute.toString().padLeft(2, '0')}';
    final nom = mio ? miNombre : '${m['from_name'] ?? contacto['display_name']}';
    final emisor = esGrupo ? miembros.where((x) => x['display_name'] == nom).toList() : <Map>[];
    final otroU = emisor.isNotEmpty ? emisor.first : contacto;
    final visto = m['read_at'] != null;
    final f = m['file'];
    final meta = Padding(
      padding: const EdgeInsets.only(left: 8, top: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (m['expires_at'] != null && !borrado) const Icon(Icons.timer_outlined, size: 13, color: Color(0xFF5B6B8C)),
        Text('${h.hour}:${h.minute.toString().padLeft(2, '0')}${m['edited_at'] != null && !borrado ? ' (editado)' : ''}${f != null && m['type'] != 'audio' && !'${f['name']}'.startsWith('nota_de_voz') && m['type'] != 'file' && !borrado ? ' · ${tam(f['size'])}' : ''}',
            style: const TextStyle(fontSize: 11, color: Color(0xFF5B6B8C))),
        if (mio && !esGrupo && !borrado && m['id'] != null) ...[
          const SizedBox(width: 4),
          Image.asset('assets/imagenes/g_check.png', width: 17, color: visto ? const Color(0xFF0066FF) : const Color(0xFF8A8A8E), colorBlendMode: BlendMode.srcIn),
        ],
      ]),
    );
    final esAudio = !borrado && f != null && (m['type'] == 'audio' || '${f['name']}'.startsWith('nota_de_voz'));
    // La nota de voz es su propio globo; solo se envuelve si lleva cita o nombre de grupo
    final suelto = (!borrado && f == null && guinoDeTexto('${m['text'] ?? ''}') != null) ||
        (esAudio && m['reply'] is! Map && (mio || !esGrupo));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => opcionesMensaje(m),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: LayoutBuilder(builder: (_, c) => Row(
          crossAxisAlignment: esAudio || mio ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          mainAxisAlignment: mio ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            if (mio && f != null && !borrado) opcionesArchivo(f),
            if (!mio) ...[
              Avatar('${otroU['username']}', (otroU['avatar'] ?? 0) as int, 38, '${otroU['status']}', punto: false),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: esAudio ? math.min(340.0, c.maxWidth - (f != null ? 82 : 44)) : math.min(c.maxWidth * .76, c.maxWidth - (f != null ? 82 : 44))),
              child: Column(crossAxisAlignment: mio ? CrossAxisAlignment.end : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: suelto && esAudio ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 9, 12, 8),
                  decoration: suelto ? null : BoxDecoration(image: DecorationImage(
                      image: AssetImage(mio ? 'assets/imagenes/g_azul.png' : 'assets/imagenes/g_blanco.png'), scale: 3,
                      centerSlice: const Rect.fromLTRB(15.4, 15.4, 17.2, 17.2), fit: BoxFit.fill)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (!mio && esGrupo) Text(nom, style: const TextStyle(fontSize: 12, color: azul)),
                    if (!borrado && m['reply'] is Map) citaVista(m['reply'] as Map),
                    Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.end, children: [
                      borrado
                          ? const Text('🚫 Se eliminó este mensaje', style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Colors.black45))
                          : cuerpo(m, mio, esAudio ? meta : null),
                      if (!esAudio) meta,
                    ]),
                  ]),
                ),
                if (!borrado) reaccionesVista(m),
              ]),
            ),
            if (f != null && !borrado && !mio) opcionesArchivo(f),
            if (mio) ...[
              const SizedBox(width: 6),
              Avatar(yo, miAvatar, 38, '', punto: false),
            ],
          ],
        )),
      ),
    );
  }

  Widget opcionesArchivo(Map f) => GestureDetector(
        onTap: () => menuArchivo(f),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Image.asset('assets/imagenes/g_compartir.png', width: 32)),
      );

  Future<void> menuArchivo(Map f) async {
    ListTile fila(BuildContext c, IconData i, String t, String v) => ListTile(leading: Icon(i, color: azul), title: Text(t), onTap: () => Navigator.pop(c, v));
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          fila(c, Icons.forward, 'Reenviar a un contacto', 'reenviar'),
          fila(c, Icons.download, 'Descargar al móvil', 'bajar'),
          fila(c, Icons.share, 'Compartir con otras apps', 'compartir'),
        ]),
      ),
    );
    if (v == 'reenviar') await reenviar(f: f);
    if (v == 'bajar') await descargar(f);
    if (v == 'compartir') await compartirArchivo(f);
  }

  Future<void> descargar(Map f) async {
    try {
      aviso(context, 'Preparando la descarga…');
      final bytes = await File(await bajar(f)).readAsBytes();
      // Abre la ventana de Android para elegir dónde guardarlo (Descargas, Música…)
      final destino = await sinSonido(() => FilePicker.platform.saveFile(fileName: '${f['name']}', bytes: bytes));
      if (destino != null && mounted) aviso(context, 'Guardado en el móvil');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> reenviar({Map? f, String texto = ''}) async {
    try {
      final cs = await api('GET', 'contacts') as List;
      if (!mounted) return;
      final c = await showDialog<Map>(
        context: context,
        builder: (d) => SimpleDialog(title: const Text('Reenviar a…'), children: [
          for (final x in cs) SimpleDialogOption(onPressed: () => Navigator.pop(d, x as Map), child: Text('${x['display_name']}', style: const TextStyle(fontSize: 17))),
        ]),
      );
      if (c == null || !mounted) return;
      aviso(context, 'Reenviando a ${c['display_name']}…');
      if (f != null) {
        await subirArchivo('POST', 'messages/${c['username']}', await bajar(f), '${f['name']}', {'text': ''});
      } else {
        await api('POST', 'messages/${c['username']}', {'text': texto});
      }
      if (mounted) aviso(context, 'Reenviado a ${c['display_name']}');
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> compartirArchivo(Map f) async {
    try {
      final ruta = await bajar(f);
      await sinSonido(() => SharePlus.instance.share(ShareParams(files: [XFile(ruta)])));
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> menuChat() async {
    FocusScope.of(context).unfocus();
    PopupMenuItem<VoidCallback> op(IconData i, String t, VoidCallback f) =>
        PopupMenuItem(value: f, child: Row(children: [Icon(i, color: azul), const SizedBox(width: 12), Text(t)]));
    final w = MediaQuery.of(context).size.width;
    final accion = await showMenu<VoidCallback>(context: context, position: RelativeRect.fromLTRB(w, 90, 8, 0), items: [
      op(Icons.search, 'Buscar en el chat', abrirBusqueda),
      op(estaSilenciado(otro) ? Icons.notifications_off : Icons.notifications_off_outlined,
          estaSilenciado(otro) ? 'Chat silenciado' : 'Silenciar chat', () => menuSilenciar(context, otro)),
      op(Icons.star, 'Mensajes destacados', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PantallaDestacados()))),
      op(Icons.push_pin_outlined, 'Mensajes fijados', () => fijados.isEmpty ? aviso(context, 'No hay mensajes fijados.') : verFijados()),
      op(Icons.location_on_outlined, 'Compartir ubicación', compartirUbicacion),
      op(Icons.poll_outlined, 'Crear encuesta', crearEncuesta),
      op(Icons.text_format, 'Estilo de texto', () => setState(() { fuentes = !fuentes; emojis = false; })),
      op(Icons.gif_box_outlined, 'GIFs y stickers', abrirGifs),
      op(Icons.person_add_alt, 'Agregar contactos', invitar),
      op(Icons.sports_esports_outlined, 'Juegos', () => esGrupo ? pronto() : menuJuegos(context, otro)),
      esGrupo ? op(Icons.logout, 'Salir del grupo', salirGrupo) : op(Icons.block, 'Bloquear contacto', bloquear),
      op(Icons.help_outline, 'Responder, reaccionar, editar...', () => aviso(context, 'Mantén pulsado un mensaje.')),
    ]);
    if (mounted) accion?.call();
  }

  // ---------- Responder, reaccionar, editar y eliminar ----------
  String resumenMensaje(Map m) {
    final t = '${m['text'] ?? ''}'.trim();
    if (t.isNotEmpty) return t;
    final f = m['file'];
    if (f == null) return '';
    return switch (m['type']) {
      'image' => '📷 Foto',
      'video' => '🎬 Vídeo',
      'audio' => '🎤 Nota de voz',
      _ => '📎 ${f['name']}',
    };
  }

  // Recuadro con el mensaje al que se responde, encima de la respuesta
  Widget citaVista(Map r) => Container(
        margin: const EdgeInsets.fromLTRB(12, 2, 24, 2),
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
        decoration: const BoxDecoration(color: Color(0x14000000), border: Border(left: BorderSide(color: azul, width: 3))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r['deleted'] == true ? 'Mensaje eliminado' : '${r['from'] == yo ? 'Tú' : (r['from_name'] ?? '')}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: azul)),
          if (r['deleted'] != true) Text('${r['text'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.black54)),
        ]),
      );

  // Reacciones debajo del mensaje; tocar una la pone o la quita
  Widget reaccionesVista(Map m) {
    final l = ((m['reactions'] ?? []) as List).cast<Map>();
    if (l.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 3),
      child: Wrap(spacing: 4, runSpacing: 4, children: [
        for (final r in l)
          InkWell(
            onTap: () => reaccionar(m, '${r['emoji']}'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: (r['users'] as List).contains(yo) ? celeste : Colors.white,
                border: Border.all(color: borde),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${r['emoji']} ${(r['users'] as List).length}', style: const TextStyle(fontSize: 13)),
            ),
          ),
      ]),
    );
  }

  Future<void> reaccionar(Map m, String emoji) async {
    try {
      await api('PUT', 'msg/${m['id']}/react', {'emoji': emoji});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> opcionesMensaje(Map m) async {
    if (m['id'] == null || m['sistema'] == true) return;
    final mio = m['from'] == yo;
    final borrado = m['deleted'] == true;
    final t = '${m['text'] ?? ''}';
    final puedeEditar = mio &&
        !borrado &&
        m['file'] == null &&
        m['poll'] == null &&
        m['type'] == 'text' &&
        DateTime.now().millisecondsSinceEpoch - (m['created_at'] as int) < 24 * 3600 * 1000;
    final accion = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!borrado)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final e in const ['👍', '❤️', '😂', '😮', '😢', '🙏'])
                  InkWell(
                    onTap: () => Navigator.pop(c, 'emoji:$e'),
                    child: Padding(padding: const EdgeInsets.all(6), child: Text(e, style: const TextStyle(fontSize: 28))),
                  ),
              ]),
            ),
          if (!borrado) ListTile(leading: const Icon(Icons.reply), title: const Text('Responder'), onTap: () => Navigator.pop(c, 'responder')),
          if (!borrado)
            ListTile(
              leading: Icon(m['pinned_at'] != null ? Icons.push_pin_outlined : Icons.push_pin),
              title: Text(m['pinned_at'] != null ? 'Quitar de fijados' : 'Fijar mensaje'),
              onTap: () => Navigator.pop(c, 'fijar'),
            ),
          if (!borrado && t.isNotEmpty && m['file'] == null)
            ListTile(leading: const Icon(Icons.forward), title: const Text('Reenviar a un contacto'), onTap: () => Navigator.pop(c, 'reenviar')),
          if (t.isNotEmpty) ListTile(leading: const Icon(Icons.copy), title: const Text('Copiar texto'), onTap: () => Navigator.pop(c, 'copiar')),
          if (!borrado && t.startsWith('⏰ Recordatorio:') && m['from'] != yo)
            ListTile(leading: const Icon(Icons.check_circle, color: Colors.green), title: const Text('Marcar como hecho'), onTap: () => Navigator.pop(c, 'hecho')),
          if (!borrado && m['file'] != null && '${m['file']['name']}'.endsWith('.guino'))
            ListTile(leading: const Icon(Icons.auto_fix_high), title: const Text('Ver guiño'), onTap: () => Navigator.pop(c, 'guino')),
          if (t.isNotEmpty && !borrado) ListTile(leading: const Icon(Icons.volume_up), title: const Text('Leer en voz alta'), onTap: () => Navigator.pop(c, 'leer')),
          if (!borrado) ListTile(leading: const Icon(Icons.star_outline), title: const Text('Destacar'), onTap: () => Navigator.pop(c, 'destacar')),
          if (!borrado) ListTile(leading: const Icon(Icons.bookmark_add), title: const Text('Guardar para después'), onTap: () => Navigator.pop(c, 'guardar')),
          if (puedeEditar) ListTile(leading: const Icon(Icons.edit), title: const Text('Editar'), onTap: () => Navigator.pop(c, 'editar')),
          if (mio && !borrado)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Eliminar para todos'),
              onTap: () => Navigator.pop(c, 'eliminar'),
            ),
        ])),
      ),
    );
    if (accion == null || !mounted) return;
    if (accion == 'reenviar') {
      await reenviar(texto: t);
    } else if (accion == 'guino') {
      await verGuinoPropio(context, m['file'] as Map);
    } else if (accion == 'hecho') {
      try {
        await api('POST', 'messages/$otro', {'text': 'Hecho: ${t.substring('⏰ Recordatorio:'.length).trim()}'});
        await cargar();
      } catch (e) {
        if (mounted) aviso(context, e);
      }
    } else if (accion == 'leer') {
      leer(t);
    } else if (accion == 'destacar') {
      final f = m['file'];
      await destacarMensaje(context, m, '${contacto['display_name']}', t.isNotEmpty ? t : (f is Map ? '📎 ${f['name']}' : ''));
    } else if (accion == 'guardar') {
      await guardarParaDespues(context, m);
    } else if (accion.startsWith('emoji:')) {
      reaccionar(m, accion.substring(6));
    } else if (accion == 'responder') {
      setState(() {
        respondiendo = m;
        editando = null;
      });
    } else if (accion == 'fijar') {
      try {
        await api(m['pinned_at'] != null ? 'DELETE' : 'PUT', 'msg/${m['id']}/pin');
        await cargar();
      } catch (e) {
        if (mounted) aviso(context, e);
      }
    } else if (accion == 'copiar') {
      await Clipboard.setData(ClipboardData(text: t));
      if (mounted) aviso(context, 'Texto copiado.');
    } else if (accion == 'editar') {
      setState(() {
        editando = m;
        respondiendo = null;
        texto.text = t;
        texto.selection = TextSelection.collapsed(offset: t.length);
      });
    } else if (accion == 'eliminar') {
      final si = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Eliminar este mensaje?'),
          content: const Text('Desaparecerá para todos en la conversación.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eliminar')),
          ],
        ),
      );
      if (si != true) return;
      try {
        await api('DELETE', 'msg/${m['id']}');
        await cargar();
      } catch (e) {
        if (mounted) aviso(context, e);
      }
    }
  }

  // ---------- Mensajes fijados ----------
  List<Map> get fijados {
    final l = mensajes.cast<Map>().where((m) => m['pinned_at'] != null && m['deleted'] != true).toList();
    l.sort((a, b) => (b['pinned_at'] as int).compareTo(a['pinned_at'] as int));
    return l;
  }

  String resumenFijado(Map m) => m['poll'] is Map ? '📊 ${m['poll']['question']}' : resumenMensaje(m);

  Widget bannerFijado() {
    final l = fijados;
    return InkWell(
      onTap: verFijados,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(0, 0, 0, 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: const Color(0xFFFFF6CC), border: Border.all(color: const Color(0xFFE2C95A)), borderRadius: BorderRadius.circular(4)),
        child: Row(children: [
          const Text('📌 '),
          Expanded(child: Text(resumenFijado(l.first), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.black87))),
          if (l.length > 1) Text('  +${l.length - 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54)),
        ]),
      ),
    );
  }

  Future<void> verFijados() async {
    final l = fijados;
    if (l.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Mensajes fijados'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(shrinkWrap: true, children: [
            for (final m in l)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(resumenFijado(m), maxLines: 3, overflow: TextOverflow.ellipsis),
                subtitle: Text(m['from'] == yo ? 'Tú' : '${m['from_name'] ?? contacto['display_name']}'),
                trailing: IconButton(
                  tooltip: 'Quitar de fijados',
                  icon: const Icon(Icons.push_pin_outlined),
                  onPressed: () async {
                    Navigator.pop(c);
                    try {
                      await api('DELETE', 'msg/${m['id']}/pin');
                      await cargar();
                    } catch (e) {
                      if (mounted) aviso(context, e);
                    }
                  },
                ),
              ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cerrar'))],
      ),
    );
  }

  // ---------- Encuestas ----------
  Widget encuestaVista(Map m) {
    final p = m['poll'] as Map;
    final ops = (p['options'] as List).cast<Map>();
    final total = ops.fold<int>(0, (a, o) => a + (o['votes'] as List).length);
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('📊 ${p['question']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
        const SizedBox(height: 6),
        for (var i = 0; i < ops.length; i++) opcionEncuesta(m, ops[i], i, total),
        Text(
          total == 0 ? 'Nadie ha votado todavía' : '$total ${total == 1 ? 'voto' : 'votos'} · toca una opción para votar o quitar tu voto',
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ]),
    );
  }

  Widget opcionEncuesta(Map m, Map o, int i, int total) {
    final votos = o['votes'] as List;
    final mio = votos.contains(yo);
    final frac = total == 0 ? 0.0 : votos.length / total;
    return InkWell(
      onTap: () => votar(m, i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(border: Border.all(color: mio ? azul : borde, width: mio ? 2 : 1), borderRadius: BorderRadius.circular(5)),
        child: Stack(children: [
          Positioned.fill(child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: frac, child: Container(color: celeste))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(children: [
              Expanded(child: Text('${o['text']}', style: const TextStyle(fontSize: 14, color: Colors.black87))),
              Text('${votos.length}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: azul)),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> votar(Map m, int i) async {
    try {
      await api('PUT', 'msg/${m['id']}/vote', {'opt': i});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> crearEncuesta() async {
    final pregunta = TextEditingController();
    final opciones = [TextEditingController(), TextEditingController()];
    final envio = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('Nueva encuesta'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: pregunta, maxLength: 120, decoration: const InputDecoration(labelText: 'Pregunta')),
              for (var i = 0; i < opciones.length; i++)
                TextField(controller: opciones[i], maxLength: 60, decoration: InputDecoration(labelText: 'Opción ${i + 1}')),
              if (opciones.length < 6)
                TextButton.icon(
                  onPressed: () => setD(() => opciones.add(TextEditingController())),
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir opción'),
                ),
              const Text('Escribe la pregunta y al menos 2 opciones.', style: TextStyle(fontSize: 11, color: Colors.black54)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final q = pregunta.text.trim().replaceAll('\n', ' ');
                final o = [for (final x in opciones) x.text.trim().replaceAll('\n', ' ')].where((x) => x.isNotEmpty).toList();
                if (q.isEmpty || o.length < 2) return;
                Navigator.pop(c, '📊 $q\n${o.map((x) => '▫️ $x').join('\n')}');
              },
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
    if (envio == null || !mounted) return;
    try {
      await api('POST', 'messages/$otro', {'text': envio});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  void cancelarCita() {
    setState(() {
      if (editando != null) texto.clear();
      editando = null;
      respondiendo = null;
    });
  }

  // Barra sobre la caja de escribir: a quién se responde, o qué mensaje se edita
  Widget barraCita() {
    final editar = editando != null;
    final m = editar ? editando! : respondiendo!;
    final quien = m['from'] == yo ? 'ti' : '${m['from_name'] ?? contacto['display_name']}';
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      padding: const EdgeInsets.fromLTRB(8, 2, 0, 2),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
      child: Row(children: [
        Expanded(
          child: Text(editar ? 'Editando tu mensaje' : 'Respondiendo a $quien: ${resumenMensaje(m)}',
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: azul)),
        ),
        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, size: 18), onPressed: cancelarCita),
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

  Future<void> compartirUbicacion() async {
    final seg = await elegirDuracion(context, 'Compartir mi ubicación');
    final min = seg == null ? null : seg ~/ 60;
    if (min == null || !mounted) return;
    try {
      if (!(await sinSonido(() => Permission.locationWhenInUse.request())).isGranted) {
        throw 'Falta el permiso de ubicación (Ajustes > Aplicaciones > Messenger Casa).';
      }
      if (!await Permission.location.serviceStatus.isEnabled) throw 'Activa la ubicación del móvil.';
      final m = await api('POST', 'messages/$otro', {'text': '📍 Ubicación en directo'});
      await api('POST', 'msg/${m['id']}/ubicacion', {'minutos': min});
      final ok = await nativo.invokeMethod('ubicacion_iniciar',
          {'url': 'https://$host/api/msg/${m['id']}/ubicacion', 'token': token, 'minutos': min});
      if (ok != true) {
        await api('DELETE', 'msg/${m['id']}/ubicacion');
        throw 'Android no permitió compartir la ubicación.';
      }
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // Debajo del mensaje: ver en el mapa y, si es mío, detener
  Widget tarjetaUbicacion(Map m) {
    final Map u = m['location'];
    final activa = u['hasta'] > DateTime.now().millisecondsSinceEpoch;
    String hora(int ms) {
      final d = DateTime.fromMillisecondsSinceEpoch(ms);
      return '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(!activa
          ? 'Ubicación terminada'
          : u['lat'] == null
              ? 'Buscando ubicación…'
              : 'Hasta las ${hora(u['hasta'])} · actualizada a las ${hora(u['visto'])}',
          style: const TextStyle(fontSize: 12, color: Colors.black54)),
      if (activa && u['lat'] != null)
        TextButton.icon(
            icon: const Icon(Icons.map),
            label: const Text('Ver en el mapa'),
            onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=${u['lat']},${u['lon']}'), mode: LaunchMode.externalApplication)),
      if (activa && m['from'] == yo)
        TextButton.icon(
            icon: const Icon(Icons.location_off),
            label: const Text('Dejar de compartir'),
            onPressed: () async {
              await nativo.invokeMethod('ubicacion_parar').catchError((_) => null);
              try {
                await api('DELETE', 'msg/${m['id']}/ubicacion');
                await cargar();
              } catch (e) {
                if (mounted) aviso(context, e);
              }
            }),
    ]);
  }

  Widget panelEmojis() => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: ActionChip(
            avatar: const Text('🎞️'),
            label: const Text('GIFs y stickers'),
            onPressed: () {
              setState(() => emojis = false);
              abrirGifs();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: ActionChip(
            avatar: const Text('📍'),
            label: const Text('Compartir ubicación'),
            onPressed: () {
              setState(() => emojis = false);
              compartirUbicacion();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: ActionChip(
            avatar: const Text('📊'),
            label: const Text('Crear encuesta'),
            onPressed: () {
              setState(() => emojis = false);
              crearEncuesta();
            },
          ),
        ),
        panelEmojisLista(),
      ]);

  Widget panelEmojisLista() => Container(
        height: 150,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: borde), borderRadius: BorderRadius.circular(6)),
        child: GridView.count(crossAxisCount: 8, padding: EdgeInsets.zero, children: [
          for (final e in emojisLista)
            InkWell(
              onTap: () {
                texto.text += e;
                texto.selection = TextSelection.collapsed(offset: texto.text.length);
                setState(() => emojis = false); // se cierra al elegir
              },
              child: Center(child: Text(e, style: const TextStyle(fontSize: 24))),
            ),
        ]),
      );

  static const _azulTexto = Color(0xFF1B4A8A);
  static const _bordeChat = Color(0xFF9DB7D5);

  void llamarA(bool video) {
    if (esGrupo) {
      if (grabando) {
        aviso(context, 'Envía o cancela la nota de voz antes de llamar.');
      } else {
        llamarGrupo(otro, '${contacto['display_name']}', video);
      }
    } else if (contacto['blocked'] == true) {
      aviso(context, 'Desbloquéalo para llamar.');
    } else if (grabando) {
      aviso(context, 'Envía o cancela la nota de voz antes de llamar.');
    } else if (contacto['status'] == 'offline') {
      aviso(context, 'No está conectado.');
    } else {
      llamar(otro, '${contacto['display_name']}', video);
    }
  }

  double get _alto => MediaQuery.of(context).size.height;

  // Punto de color + estado (Disponible, Ocupado...) + mensaje personal
  Widget estadoPerfil(String estado) {
    final conectados = miembros.where((x) => x['status'] != 'offline').length;
    final txt = esGrupo ? '$conectados de ${miembros.length} conectados' : (estado == 'offline' ? 'No conectado' : (estados[estado] ?? 'Disponible'));
    final msg = esGrupo ? '' : '${contacto['status_text'] ?? ''}'.trim();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: Text(msg.isEmpty ? txt : '$txt · $msg', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.2, color: Colors.white)),
      ),
    ]);
  }

  void pronto() => aviso(context, 'Esta función estará activa en una próxima versión.');

  Widget icono(String img, String ayuda, VoidCallback accion) => Tooltip(
        message: ayuda,
        child: InkWell(onTap: accion, child: Padding(padding: const EdgeInsets.all(2), child: Image.asset('assets/imagenes/$img.png', fit: BoxFit.contain))),
      );

  Future<void> bloquear() async {
    if (esGrupo) return pronto();
    final ya = contacto['blocked'] == true;
    final nombre = '${contacto['display_name']}';
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(ya ? '¿Desbloquear a $nombre?' : '¿Bloquear a $nombre?'),
        content: ya ? null : const Text('Te verá como desconectado y no podrá escribirte ni llamarte.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ya ? 'Desbloquear' : 'Bloquear')),
        ],
      ),
    );
    if (si != true) return;
    try {
      await api(ya ? 'DELETE' : 'PUT', 'block/$otro');
      if (mounted) setState(() => contacto = {...contacto, 'blocked': !ya});
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // ---------- Menú de opciones del chat ----------
  // ---------- Buscar en la conversación ----------
  bool buscando = false, cargandoTodo = false;
  final consulta = TextEditingController();
  final scroll = ScrollController();
  final claves = <Object, GlobalKey>{};
  List historial = [];
  List<Map> halladas = [];
  int actual = 0;

  String _plano(String t) {
    var x = t.toLowerCase();
    const de = 'áéíóúü', a = 'aeiouu';
    for (var i = 0; i < de.length; i++) {
      x = x.replaceAll(de[i], a[i]);
    }
    return x;
  }

  Future<void> abrirBusqueda() async {
    setState(() {
      buscando = cargandoTodo = true;
      emojis = fuentes = false;
      historial = [...mensajes];
    });
    try {
      // Trae también los mensajes antiguos
      while (historial.isNotEmpty && mounted && buscando) {
        final viejos = await api('GET', 'messages/$otro?limit=200&before=${historial.first['id']}') as List;
        historial = [...viejos, ...historial];
        if (viejos.length < 200) break;
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) {
      setState(() => cargandoTodo = false);
      buscar(consulta.text);
    }
  }

  void buscar(String q) {
    final p = _plano(q.trim());
    setState(() {
      halladas = p.isEmpty
          ? []
          : historial.cast<Map>().where((m) => _plano('${m['text'] ?? ''} ${m['file']?['name'] ?? ''}').contains(p)).toList();
      actual = halladas.isEmpty ? 0 : halladas.length - 1;
    });
    irA();
  }

  void irA() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (halladas.isEmpty) return;
        final c = claves[halladas[actual]['id']]?.currentContext;
        if (c != null) Scrollable.ensureVisible(c, alignment: .5, duration: const Duration(milliseconds: 250));
      });

  void mover(int d) {
    if (halladas.isEmpty) return;
    setState(() => actual = (actual + d) % halladas.length);
    irA();
  }

  void cerrarBusqueda() => setState(() {
        buscando = false;
        halladas = [];
        consulta.clear();
      });

  Widget barraBusqueda() => Container(
        color: const Color(0xFFEAF6FD),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back), onPressed: cerrarBusqueda),
          Expanded(
            child: TextField(
              controller: consulta,
              onChanged: buscar,
              decoration: const InputDecoration(hintText: 'Buscar...', border: InputBorder.none),
            ),
          ),
          Text(cargandoTodo ? '...' : halladas.isEmpty ? '0' : '${actual + 1}/${halladas.length}'),
          IconButton(icon: const Icon(Icons.keyboard_arrow_up), onPressed: () => mover(-1)),
          IconButton(icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => mover(1)),
        ]),
      );

  Widget conversacion(List<Map> todos) {
    const consejo = Padding(
      padding: EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Text('Nunca facilites tu contraseña ni el número de tu tarjeta de crédito en una conversación de mensajería instantánea.',
          style: TextStyle(fontSize: 14, color: Color(0xFF6B6B6B))),
    );
    if (!buscando) {
      final extra = escribiendo ? 1 : 0;
      return Scrollbar(
        controller: scroll,
        child: ListView.builder(
          controller: scroll,
          reverse: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: todos.length + 1 + extra,
          itemBuilder: (_, i) {
            if (i < extra) {
              return Padding(
                padding: const EdgeInsets.only(left: 10, top: 4),
                child: Row(children: [
                  Avatar('${contacto['username']}', (contacto['avatar'] ?? 0) as int, 38, '${contacto['status']}', punto: false),
                  const SizedBox(width: 6),
                  const Escribiendo(),
                ]),
              );
            }
            final j = i - extra;
            return j == todos.length ? consejo : conFecha(todos[todos.length - 1 - j]);
          },
        ),
      );
    }
    return SingleChildScrollView(
      controller: scroll,
      reverse: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final m in historial.cast<Map>())
          Container(
            key: claves.putIfAbsent(m['id'], () => GlobalKey()),
            color: halladas.isNotEmpty && halladas[actual]['id'] == m['id']
                ? const Color(0xFFFFE27A)
                : halladas.any((h) => h['id'] == m['id']) ? const Color(0xFFFFF6CC) : null,
            child: conFecha(m),
          ),
      ]),
    );
  }

  void desplazar(double d) {
    if (scroll.hasClients) {
      scroll.animateTo((scroll.offset + d).clamp(0, scroll.position.maxScrollExtent).toDouble(),
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  // Barra deslizadora: la lista va invertida (posición 0 = abajo del todo)
  Widget barraScroll(double s) {
    Widget flecha(IconData i, double d) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => desplazar(d),
        child: SizedBox(height: 22, child: FittedBox(child: Icon(i, color: const Color(0xFF7F93A8)))));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      flecha(Icons.arrow_drop_up, 200),
      Expanded(
        child: Container(
          decoration: BoxDecoration(color: const Color(0xFFE6EFF6), border: Border.all(color: const Color(0xFFB5C7D6)), borderRadius: BorderRadius.circular(10)),
          child: LayoutBuilder(builder: (_, c) => AnimatedBuilder(
                animation: scroll,
                builder: (_, __) {
                  var max = 0.0, f = 0.0, alto = c.maxHeight;
                  if (scroll.hasClients && scroll.position.hasContentDimensions) {
                    max = scroll.position.maxScrollExtent;
                    final vista = scroll.position.viewportDimension;
                    alto = (c.maxHeight * vista / (vista + max)).clamp(math.min(50.0, c.maxHeight), c.maxHeight).toDouble();
                    if (max > 0) f = (scroll.offset / max).clamp(0.0, 1.0).toDouble();
                  }
                  final libre = c.maxHeight - alto;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragUpdate: (d) {
                      if (libre > 0) scroll.jumpTo((scroll.offset - d.delta.dy * max / libre).clamp(0.0, max).toDouble());
                    },
                    child: Stack(children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: libre * (1 - f),
                        height: alto,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0xFFF8FBFD), Color(0xFFCBDCEA)]),
                              border: Border.fromBorderSide(BorderSide(color: Color(0xFF8FA9BF), width: 1.2)),
                              borderRadius: BorderRadius.all(Radius.circular(10))),
                        ),
                      ),
                    ]),
                  );
                },
              )),
        ),
      ),
      flecha(Icons.arrow_drop_down, -200),
    ]);
  }

  Widget panelGrabacion() {
    final min = (segundosGrab ~/ 60).toString().padLeft(2, '0');
    final seg = (segundosGrab % 60).toString().padLeft(2, '0');
    const rojo = Color(0xFFD9382C);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _bordeChat), borderRadius: BorderRadius.circular(3)),
          child: Row(children: [
            Icon(Icons.circle, size: 12, color: parpadeo ? rojo : const Color(0x40D9382C)),
            const SizedBox(width: 6),
            Text('$min:$seg', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: enviando ? null : cancelarGrabacion,
                  icon: const Icon(Icons.delete_outline, color: rojo, size: 20),
                  label: const Text('Cancelar', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: rojo, fontSize: 13)),
                ),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  // Voz a texto: lo que se dicta se escribe en la caja de mensaje para revisarlo y enviarlo
  final stt.SpeechToText voz = stt.SpeechToText();
  bool dictando = false;
  String baseDictado = '';

  bool aceptaDictado = false;
  String? idioma;

  Timer? relojVoz, relojAnuncio;
  bool oido = false, iniciandoVoz = false;
  String? anuncio; // aviso pequeño sobre la caja de escribir

  void anunciar(String t, {bool fijo = false}) {
    relojAnuncio?.cancel();
    if (!mounted) return;
    setState(() => anuncio = t);
    if (!fijo) {
      relojAnuncio = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => anuncio = null);
      });
    }
  }

  // Único punto donde se apaga el dictado: así el puntito rojo nunca se queda pegado
  void terminarDictado() {
    if (!dictando) return;
    dictando = false;
    aceptaDictado = false;
    relojVoz?.cancel();
    voz.cancel();
    anunciar(oido ? 'Listo, ya puedes enviar' : 'No te he oído. Inténtalo de nuevo');
  }

  void esperarVoz(int segundos) {
    relojVoz?.cancel();
    relojVoz = Timer(Duration(seconds: segundos), terminarDictado);
  }

  Future<void> dictar() async {
    if (dictando) {
      // Segundo toque: se para de escuchar y se termina de escribir (no envía solo)
      anunciar('Transcribiendo… espera', fijo: true);
      esperarVoz(3);
      await voz.stop();
      return;
    }
    if (iniciandoVoz) return;
    if (grabando || subiendo) return aviso(context, 'Termina la nota de voz o el envío antes de dictar.');
    iniciandoVoz = true;
    try {
      if (!await voz.initialize()) {
        if (mounted) aviso(context, 'Este móvil no permite el dictado por voz, o falta el permiso del micrófono.');
        return;
      }
      // El motor de voz es único: hay que apuntar los avisos a este chat cada vez
      voz.statusListener = (s) {
        if (s == 'done') terminarDictado();
        if (s == 'notListening' && dictando) esperarVoz(3);
      };
      voz.errorListener = (e) {
        terminarDictado();
        if (e.errorMsg.contains('permission') || e.errorMsg.contains('network')) {
          anunciar('No se pudo dictar. Revisa el micrófono y la conexión');
        }
      };
      if (idioma == null) {
        try {
          final ls = await voz.locales();
          final es = ls.where((x) => x.localeId.toLowerCase().replaceAll('-', '_') == 'es_es');
          idioma = es.isNotEmpty ? es.first.localeId : (await voz.systemLocale())?.localeId;
        } catch (_) {}
      }
      if (!mounted) return;
      baseDictado = texto.text.trim().isEmpty ? '' : '${texto.text.trimRight()} ';
      aceptaDictado = true;
      oido = false;
      setState(() => dictando = true);
      anunciar('Habla… podrás enviar al terminar', fijo: true);
      esperarVoz(8); // si nadie habla, se apaga solo
      await voz.listen(
        localeId: idioma,
        pauseFor: const Duration(seconds: 5),
        listenFor: const Duration(seconds: 120),
        listenOptions: stt.SpeechListenOptions(partialResults: true, listenMode: stt.ListenMode.dictation, onDevice: false, autoPunctuation: true),
        onResult: (r) {
          if (!mounted || !aceptaDictado) return;
          if (r.recognizedWords.isNotEmpty) {
            oido = true;
            texto.text = baseDictado + r.recognizedWords;
            texto.selection = TextSelection.collapsed(offset: texto.text.length);
            // Muestra siempre lo último que se ha dictado
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && textoScroll.hasClients) textoScroll.jumpTo(textoScroll.position.maxScrollExtent);
            });
          }
          if (r.finalResult) {
            terminarDictado();
          } else {
            esperarVoz(8);
          }
        },
      );
    } catch (_) {
      terminarDictado();
    } finally {
      iniciandoVoz = false;
    }
  }

  // ---------- Fecha flotante al desplazarse ----------
  final fechaVista = ValueNotifier<String?>(null);
  final zonaChat = GlobalKey();
  Timer? relojFecha;

  String nombreDia(int ms) {
    const meses = ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'];
    final d = DateTime.fromMillisecondsSinceEpoch(ms), hoy = DateTime.now();
    final dias = DateTime.utc(hoy.year, hoy.month, hoy.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
    final t = '${d.day} de ${meses[d.month - 1]}${d.year == hoy.year ? '' : ' de ${d.year}'}';
    return dias == 0 ? 'Hoy, $t' : (dias == 1 ? 'Ayer, $t' : t);
  }

  final marcas = <_MarcaState>{};

  void mostrarFecha() {
    final area = zonaChat.currentContext?.findRenderObject() as RenderBox?;
    if (area == null || !area.hasSize) return;
    int? dia;
    var mejor = double.infinity;
    for (final x in marcas) {
      final caja = x.context.findRenderObject() as RenderBox?;
      if (caja == null || !caja.attached || !caja.hasSize) continue;
      final y = caja.localToGlobal(Offset.zero, ancestor: area).dy;
      if (y + caja.size.height > 8 && y < mejor) {
        mejor = y;
        dia = x.widget.ms;
      }
    }
    if (dia == null) return;
    fechaVista.value = nombreDia(dia);
    relojFecha?.cancel();
    relojFecha = Timer(const Duration(milliseconds: 1800), () => fechaVista.value = null);
  }

  Widget conFecha(Map m) => _Marca(m['created_at'] as int, marcas, linea(m), key: ValueKey('f${m['id'] ?? m['created_at']}'));

  // Globo de la fecha (globo_fecha.png): solo se estira el centro, las puntas no se deforman
  Widget pastilla(String t) => Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: const BoxDecoration(image: DecorationImage(
            image: AssetImage('assets/imagenes/globo_fecha.png'), scale: 3.125,
            centerSlice: Rect.fromLTRB(16, 15.7, 159.3, 16.3), fit: BoxFit.fill)),
        child: Text(t, style: const TextStyle(fontSize: 13, color: Color(0xFF0B1B4A))),
      );

  // Aviso del dictado: naranja mientras trabaja, verde al terminar, rojo si falla
  Widget globoAviso(String t) {
    final listo = t.startsWith('Listo'), fallo = t.startsWith('No ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: Color(listo ? 0xFF1E8A3C : (fallo ? 0xFFC62828 : 0xFFD35400)),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(listo ? Icons.check_circle : (fallo ? Icons.mic_off : Icons.mic), color: Colors.white, size: 19),
        const SizedBox(width: 7),
        Flexible(
          child: Text(t, textAlign: TextAlign.center, style: const TextStyle(
              fontFamily: 'Nunito', fontVariations: [FontVariation('wght', 800)], fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white)),
        ),
      ]),
    );
  }

  Widget botonImg(String img, String ayuda, VoidCallback? alTocar, {bool rojo = false}) => Semantics(
        button: true,
        label: ayuda,
        child: GestureDetector(
          onTap: alTocar,
          child: Container(
            foregroundDecoration: rojo ? BoxDecoration(color: Colors.red.withOpacity(.35), borderRadius: BorderRadius.circular(8)) : null,
            child: Image.asset('assets/imagenes/$img', fit: BoxFit.contain, filterQuality: FilterQuality.medium),
          ),
        ),
      );

  Widget botonVoz() => botonImg('chat_voz.png', 'Voz a texto', dictar, rojo: dictando);

  Widget botonEnviar() => Opacity(
        opacity: subiendo ? .4 : 1,
        child: botonImg('chat_enviar.png', 'Enviar', subiendo
            ? null
            : enviar),
      );

  Widget boton(String ayuda, VoidCallback f) => Semantics(
        button: true,
        label: ayuda,
        child: Material(type: MaterialType.transparency, child: InkWell(borderRadius: BorderRadius.circular(16), onTap: f)),
      );

  @override
  Widget build(BuildContext context) {
    final estado = '${contacto['status']}';
    final nombre = '${contacto['display_name']}';
    final primero = esGrupo && miembros.isNotEmpty ? miembros.first : contacto;
    final todos = <Map>[...mensajes.cast<Map>(), ...locales]..sort((a, b) => (a['created_at'] as int).compareTo(b['created_at'] as int));
    return PopScope(
      canPop: !buscando,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) cerrarBusqueda();
      },
      child: Transform.translate(
        offset: Offset(salto, 0),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light),
          child: Scaffold(
            body: LayoutBuilder(builder: (context, caja) {
              final s = caja.maxWidth / 672; // medidas sobre el fondo de 672 x 1494
              Widget arriba(double x, double y, double w, double h, Widget c) =>
                  Positioned(left: x * s, top: y * s, width: w * s, height: h * s, child: c);
              Widget abajo(double x, double b, double w, double h, Widget c) =>
                  Positioned(left: x * s, bottom: b * s, width: w * s, height: h * s, child: c);
              Widget zona(double x, double y, double w, double h, String t, VoidCallback f) => arriba(x, y, w, h, boton(t, f));
              return Stack(children: [
                Positioned.fill(
                  child: Image.asset('assets/imagenes/fondo_chat.jpg',
                      scale: 1 / s, fit: BoxFit.fill, centerSlice: Rect.fromLTRB(2 * s, 300 * s, 670 * s, 1100 * s)),
                ),
                zona(8, 92, 70, 70, 'Volver', () => Navigator.maybePop(context)),
                zona(448, 92, 72, 70, 'Videollamada', () => llamarA(true)),
                zona(530, 92, 72, 70, 'Llamada', () => llamarA(false)),
                zona(606, 92, 56, 70, 'Más opciones', menuChat),
                arriba(78, 84, 92, 92, GestureDetector(
                    onLongPress: esGrupo ? () => opcionesMiembro(primero) : null,
                    child: FittedBox(child: esGrupo
                        ? Image.asset('assets/imagenes/grupo.png')
                        : Avatar('${primero['username']}', (primero['avatar'] ?? 0) as int, 68, '${primero['status']}')))),
                arriba(196, 88, 248, 84, Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${temporal > 0 ? '⏱ ' : ''}$nombre', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.bold, color: Colors.white)),
                  estadoPerfil(estado),
                ])),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 240 * s,
                  bottom: 336 * s,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (fijados.isNotEmpty) bannerFijado(),
                    Expanded(
                      child: Stack(children: [
                        Positioned.fill(
                          child: KeyedSubtree(key: zonaChat, child: FondoVivo(de: otro, child: conversacion(todos))),
                        ),
                        Positioned(
                          top: 4,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Center(child: ValueListenableBuilder<String?>(
                                valueListenable: fechaVista, builder: (_, t, __) => t == null ? const SizedBox() : pastilla(t))),
                          ),
                        ),
                        if (anuncio != null) Positioned(bottom: 6, left: 12, right: 12, child: IgnorePointer(child: Center(child: globoAviso(anuncio!)))),
                      ]),
                    ),
                  ]),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 336 * s,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (subiendo) const LinearProgressIndicator(),
                    if (respondiendo != null || editando != null) barraCita(),
                    if (pend != null) vistaPrevia(),
                    if (emojis) panelEmojis(),
                    if (fuentes) PanelFuentes(alCambiar: () => setState(() {})),
                  ]),
                ),
                abajo(20, 236, 68, 68, boton('Emoticonos', () { if (!grabando) setState(() { emojis = !emojis; fuentes = false; }); })),
                abajo(405, 234, 70, 70, boton('Enviar archivo', () { if (!subiendo && !grabando) menuAdjuntar(); })),
                abajo(482, 234, 66, 70, boton('Nota de voz', iniciarGrabacion)),
                abajo(572, 224, 88, 90, boton('Enviar', () { if (!subiendo) enviar(); })),
                abajo(9, 86, 128, 105, boton('Guiños', elegirGuino)),
                abajo(140, 86, 128, 105, boton('Zumbido', zumbar)),
                abajo(271, 86, 128, 105, boton('Mensajes temporales', menuTemporales)),
                abajo(402, 86, 128, 105, boton('Voz a texto', dictar)),
                abajo(533, 86, 128, 105, boton('Escritura a mano', abrirDibujo)),
                abajo(102, 230, 296, 80, Listener(
                    onPointerDown: (_) {
                      foco.canRequestFocus = true;
                      if (!puedeEscribir) setState(() => puedeEscribir = true);
                    },
                    child: Center(child: TextField(
                      controller: texto,
                      scrollController: textoScroll,
                      focusNode: foco,
                      canRequestFocus: puedeEscribir,
                      minLines: 1,
                      maxLines: 2,
                      style: EstiloTexto.aplicar(const TextStyle(fontSize: 16, color: Colors.black)).copyWith(fontSize: 15, height: 1.2),
                      decoration: InputDecoration.collapsed(
                          hintText: pend != null ? 'Añade un comentario' : 'Escribe un mensaje',
                          hintStyle: const TextStyle(color: Color(0xFF7A89A8), fontSize: 16)),
                      onChanged: (_) {
                        actividad();
                        if (DateTime.now().difference(ultimoAviso).inSeconds < 2) return;
                        ultimoAviso = DateTime.now();
                        canal?.sink.add(jsonEncode({'type': 'typing', 'to': otro}));
                      },
                    )))),
                if (dictando) abajo(455, 190, 24, 24, const Icon(Icons.fiber_manual_record, color: Colors.red)),
                if (grabando) abajo(14, 225, 644, 100, FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 560 * s, child: panelGrabacion()))),
                if (buscando) Positioned(left: 0, right: 0, top: 80 * s, child: barraBusqueda()),
                if (guinoActivo != null)
                  Positioned.fill(child: GuinoVista(guinoActivo!, () => iniciarGuino(_serieGuino), cerrarGuino, key: ValueKey(_serieGuino))),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

class Escribiendo extends StatefulWidget {
  const Escribiendo({super.key});
  @override
  State<Escribiendo> createState() => _EscribiendoState();
}

class _EscribiendoState extends State<Escribiendo> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 72,
        height: 44,
        child: Stack(alignment: Alignment.center, children: [
          Image.asset('assets/imagenes/g_escribe.png', fit: BoxFit.fill, width: 72, height: 44),
          AnimatedBuilder(
            animation: a,
            builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(shape: BoxShape.circle,
                      color: Color.lerp(const Color(0xFFA9CDFB), const Color(0xFF0A74FF), (a.value * 3).floor() == i ? 1 : .25)),
                ),
            ]),
          ),
        ]),
      );
}

// ---------- Globo de texto con rabito en la esquina de abajo, hacia quien escribe ----------
class _Globo extends ShapeBorder {
  final bool derecha;
  const _Globo(this.derecha);
  static const rabo = 7.0;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final w = rect.width, h = rect.height;
    final r = math.min(18.0, h / 2);
    final b = w - rabo; // borde del cuerpo del globo
    final p = Path()
      ..moveTo(r, 0)
      ..lineTo(b - r, 0)
      ..arcToPoint(Offset(b, r), radius: Radius.circular(r))
      ..lineTo(b, h - math.min(13.0, h - r))
      ..quadraticBezierTo(b, h - 3, w, h) // punta del rabito
      ..quadraticBezierTo(b - 4, h + 1, b - 11, h - 3)
      ..quadraticBezierTo(b - 15, h, b - 20, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
    if (derecha) return p.shift(rect.topLeft);
    // Espejo para los mensajes de la otra persona
    final espejo = Float64List.fromList([-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, w, 0, 0, 1]);
    return p.transform(espejo).shift(rect.topLeft);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

// ---------- Reproductor de notas de voz ----------
_NotaVozState? _notaActiva;

class _Marca extends StatefulWidget {
  final int ms;
  final Set<_MarcaState> lista;
  final Widget child;
  const _Marca(this.ms, this.lista, this.child, {super.key});
  @override
  State<_Marca> createState() => _MarcaState();
}

class _MarcaState extends State<_Marca> {
  @override
  void initState() {
    super.initState();
    widget.lista.add(this);
  }

  @override
  void dispose() {
    widget.lista.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class NotaVoz extends StatefulWidget {
  final Map f;
  final int? fecha;
  final bool mio;
  final Widget? pie; // hora y doble check
  const NotaVoz(this.f, {this.fecha, this.mio = true, this.pie, super.key});
  @override
  State<NotaVoz> createState() => _NotaVozState();
}

class _NotaVozState extends State<NotaVoz> {
  AudioPlayer? p;
  final subs = <StreamSubscription>[];
  bool sonando = false, cargando = false;
  Duration dur = Duration.zero, pos = Duration.zero;
  String? ruta;

  void pausar() {
    p?.pause();
  }

  // Si Flutter reutiliza este widget para otro mensaje, se descarta lo cargado del anterior
  @override
  void didUpdateWidget(NotaVoz old) {
    super.didUpdateWidget(old);
    if (old.f['url'] != widget.f['url']) {
      for (final x in subs) {
        x.cancel();
      }
      subs.clear();
      p?.dispose();
      p = null;
      ruta = null;
      sonando = false;
      cargando = false;
      dur = Duration.zero;
      pos = Duration.zero;
      preparar();
    }
  }

  // Descarga la nota y lee su duración, para mostrarla antes de reproducir
  Future<void> preparar() async {
    if (p != null || cargando) return;
    final url = widget.f['url'];
    setState(() => cargando = true);
    try {
      final r = await bajar(widget.f);
      if (!mounted || url != widget.f['url']) return;
      final jug = AudioPlayer();
      p = jug;
      subs.add(jug.onPlayerStateChanged.listen((e) {
        if (!mounted) return;
        setState(() => sonando = e == PlayerState.playing);
      }));
      subs.add(jug.onDurationChanged.listen((d) {
        if (mounted) setState(() => dur = d);
      }));
      subs.add(jug.onPositionChanged.listen((d) {
        if (mounted) setState(() => pos = d);
      }));
      subs.add(jug.onPlayerComplete.listen((_) {
        if (mounted) setState(() => pos = Duration.zero);
      }));
      ruta = r;
      await jug.setSource(DeviceFileSource(r));
      final d = await jug.getDuration();
      if (mounted && d != null) setState(() => dur = d);
    } catch (_) {
      // si falla, se reintenta al pulsar reproducir
    }
    if (mounted) setState(() => cargando = false);
  }

  double velocidad = 1;

  Future<void> cambiarVelocidad() async {
    setState(() => velocidad = velocidad == 1 ? 1.5 : (velocidad == 1.5 ? 2 : 1));
    if (sonando) await p?.setPlaybackRate(velocidad);
  }

  Future<void> alternar() async {
    if (cargando) return;
    try {
      if (sonando) {
        await p?.pause();
        return;
      }
      if (_notaActiva != null && _notaActiva != this) _notaActiva!.pausar();
      await preparar();
      if (p == null || !mounted) return;
      _notaActiva = this;
      if (pos == Duration.zero) {
        await p!.play(DeviceFileSource(ruta!));
      } else {
        await p!.resume();
      }
      await p!.setPlaybackRate(velocidad);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) preparar();
    });
  }

  @override
  void dispose() {
    for (final s in subs) {
      s.cancel();
    }
    if (_notaActiva == this) _notaActiva = null;
    p?.dispose();
    super.dispose();
  }

  String mmss(Duration d) => '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final total = dur.inMilliseconds;
    final f = total > 0 ? (pos.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
    void ir(double x, double w) {
      if (total > 0 && p != null && w > 0) p!.seek(Duration(milliseconds: ((x / w).clamp(0.0, 1.0) * total).toInt()));
    }

    String corto(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    const marino = Color(0xFF1D3F75);
    const dato = TextStyle(fontSize: 11.5, color: marino);
    return Container(
      width: 340,
      padding: const EdgeInsets.fromLTRB(9, 8, 12, 7),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: widget.mio ? const [Color(0xFFF5F9FF), Color(0xFFCDE3FC), Color(0xFFA6CFFC)] : const [Color(0xFFFFFFFF), Color(0xFFEDF3FD), Color(0xFFD6E6FB)]),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: const Color(0xFFA9CCF6), width: 1.2),
        boxShadow: const [BoxShadow(color: Color(0x1F1B5FC0), blurRadius: 5, offset: Offset(0, 2))],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: alternar,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0FA3FF), Color(0xFF0557F0)]),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: const [BoxShadow(color: Color(0x400560F0), blurRadius: 6)],
            ),
            child: Icon(sonando ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 32),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Padding(padding: const EdgeInsets.only(top: 5), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: LayoutBuilder(builder: (_, c) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (e) => ir(e.localPosition.dx, c.maxWidth),
                      onHorizontalDragUpdate: (e) => ir(e.localPosition.dx, c.maxWidth),
                      child: SizedBox(height: 36, width: c.maxWidth, child: CustomPaint(painter: _Onda(f, sonando || pos > Duration.zero))),
                    )),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: cambiarVelocidad,
                child: Container(
                  width: 42,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFF0A6CE0), borderRadius: BorderRadius.circular(14)),
                  child: Text(velocidad == 1.5 ? '1,5x' : '${velocidad.toInt()}x', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(children: [
                    const Icon(Icons.headphones, size: 14, color: marino),
                    const SizedBox(width: 3),
                    Text('${corto(pos)}/${corto(dur)}', style: dato),
                    const Text('  |  ', style: TextStyle(fontSize: 12, color: Color(0xFF0A6CE0))),
                    const Icon(Icons.description, size: 13, color: Color(0xFF0A6CE0)),
                    const SizedBox(width: 3),
                    Text(tam(widget.f['size'] ?? 0), style: dato),
                  ]),
                ),
              ),
              if (widget.pie != null) widget.pie!,
            ]),
          ])),
        ),
      ]),
    );
  }
}

// Onda de la nota de voz: lo ya escuchado queda en azul fuerte
class _Onda extends CustomPainter {
  final double avance;
  final bool empezada;
  _Onda(this.avance, this.empezada);

  static const alturas = [.2, .36, .32, .7, .68, 1.0, .68, .34, .13, .38, .66, .96, .88, .66, .49, .31, .68, .92, .76, .56, .42, .38, .52, .72, .40, .34, .22];

  @override
  void paint(Canvas c, Size t) {
    final paso = t.width / alturas.length;
    for (var i = 0; i < alturas.length; i++) {
      final g = (i + .5) / alturas.length;
      final color = empezada
          ? (g <= avance ? const Color(0xFF0563E0) : const Color(0xFF93C2F7))
          : Color.lerp(const Color(0xFF0B7BEA), const Color(0xFF8BC2F8), g)!;
      final x = paso * (i + .5), h = t.height * alturas[i] / 2;
      c.drawLine(Offset(x, t.height / 2 - h), Offset(x, t.height / 2 + h), Paint()
        ..color = color
        ..strokeWidth = paso * .55
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_Onda o) => o.avance != avance || o.empezada != empezada;
}

// ---------- Visores ----------
class Visor extends StatelessWidget {
  final Map f;
  const Visor(this.f, {super.key});
  @override
  Widget build(BuildContext context) {
    final dibujo = '${f['name']}'.startsWith('dibujo_');
    return Scaffold(
      backgroundColor: dibujo ? Colors.white : Colors.black,
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 6,
              child: SizedBox.expand(
                child: Image.network('https://$host${f['url']}',
                    headers: {'Authorization': 'Bearer $token'},
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.grey, size: 64)),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Semantics(
              button: true,
              label: 'Cerrar',
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 46,
                  height: 34,
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE8968A), Color(0xFFC93A24), Color(0xFFB0270F)], stops: [0, .5, 1]),
                      border: Border.all(color: Colors.white, width: 1.5),
                      borderRadius: BorderRadius.circular(5)),
                  child: const Icon(Icons.close, color: Colors.white, size: 26),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// 75 segundos -> 1:15 ; 3725 segundos -> 1:02:05
String _tiempo(Duration d) {
  String dos(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours, mi = d.inMinutes.remainder(60), se = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${dos(mi)}:${dos(se)}' : '$mi:${dos(se)}';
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
                    VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.fromLTRB(12, 12, 12, 4)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(_tiempo(c.value.position), style: const TextStyle(color: Colors.white, fontSize: 14)),
                        Text(_tiempo(c.value.duration), style: const TextStyle(color: Colors.white70, fontSize: 14)),
                      ]),
                    ),
                    IconButton(
                        icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 40),
                        onPressed: () => c.value.isPlaying ? c.pause() : c.play()),
                    TextButton(
                        onPressed: () {
                          final v = c.value.playbackSpeed;
                          c.setPlaybackSpeed(v == 1 ? 1.5 : (v == 1.5 ? 2 : 1));
                        },
                        child: Text('Velocidad ${'${c.value.playbackSpeed}'.replaceAll('.0', '').replaceAll('.', ',')}x', style: const TextStyle(color: Colors.white, fontSize: 16))),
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
