import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'calendario.dart';
import 'candado.dart';
import 'fuentes.dart';

// ---------- Cada cuenta conserva en el móvil su propia configuración ----------
// La app usa siempre las mismas claves y carpetas. Al entrar con OTRA cuenta,
// lo de la anterior se aparta y se recupera lo de la nueva.
const _ajustes = [
  'paga', 'paga_meta', 'guardados', 'grabmeta', 'sos_contacto', 'voz', 'lluvia', 'fuente',
  'negrita', 'cursiva', 'fondo_vivo', 'lector', 'conectadosArriba', 'candado', 'autoAusente', 'gmail', 'noticias', 'noticias_fav',
];
const _carpetas = ['notas', 'grabando', 'pendientes'];

Future<void> cambiarCuenta(String nueva) async {
  final p = await SharedPreferences.getInstance();
  // La primera vez, lo que ya hay en el móvil es de la última cuenta que entró
  final anterior = p.getString('duenoDatos') ?? p.getString('yo') ?? '';
  if (anterior.isNotEmpty && anterior != nueva) {
    await _apartar(p, anterior);
    await _recuperar(p, nueva);
    await EstiloTexto.cargar();
    candadoActivo = p.getBool('candado') ?? false;
  }
  await p.setString('duenoDatos', nueva);
}

Future<void> _apartar(SharedPreferences p, String u) async {
  final datos = <String, Object>{};
  for (final k in _ajustes) {
    final v = p.get(k);
    if (v != null) datos[k] = v;
    await p.remove(k);
  }
  await p.setString('cuenta_$u', jsonEncode(datos));

  // Los recordatorios dejan de sonar mientras la cuenta no esté en uso
  try {
    final l = await leerRecordatorios();
    await p.setString('cuentaRec_$u', jsonEncode(l));
    for (final r in l) {
      await canalRec.invokeMethod('borrar', r['id']);
    }
  } catch (_) {}

  final base = (await getApplicationDocumentsDirectory()).path;
  for (final c in _carpetas) {
    await _mover('$base/$c', '$base/cuentas/${Uri.encodeComponent(u)}/$c');
  }
}

Future<void> _recuperar(SharedPreferences p, String u) async {
  final datos = jsonDecode(p.getString('cuenta_$u') ?? '{}') as Map<String, dynamic>;
  for (final e in datos.entries) {
    final v = e.value;
    if (v is bool) await p.setBool(e.key, v);
    if (v is int) await p.setInt(e.key, v);
    if (v is String) await p.setString(e.key, v);
  }

  try {
    for (final r in jsonDecode(p.getString('cuentaRec_$u') ?? '[]') as List) {
      await canalRec.invokeMethod('guardar', jsonEncode(r));
    }
  } catch (_) {}

  final base = (await getApplicationDocumentsDirectory()).path;
  for (final c in _carpetas) {
    await _mover('$base/cuentas/${Uri.encodeComponent(u)}/$c', '$base/$c');
  }
}

// Mueve los archivos uno a uno para no pisar nada si la carpeta ya existe
Future<void> _mover(String de, String a) async {
  final origen = Directory(de);
  if (!await origen.exists()) return;
  await Directory(a).create(recursive: true);
  await for (final f in origen.list()) {
    try {
      await f.rename('$a/${f.path.split('/').last}');
    } catch (_) {}
  }
}
