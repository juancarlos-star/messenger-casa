import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'main.dart';

// Notificaciones con la app cerrada (Firebase Cloud Messaging).
// Android muestra la notificación solo; aquí únicamente registramos el móvil.
bool pushListo = false;
String errorInicio = '';

Future<void> iniciarPush() async {
  try {
    await Firebase.initializeApp();
    pushListo = true;
    FirebaseMessaging.instance.onTokenRefresh.listen((_) => registrarPush(pedirPermiso: false));
  } catch (e) {
    errorInicio = '$e';
  }
}

// Envía al servidor el identificador de este móvil y devuelve un informe
Future<String> registrarPush({bool pedirPermiso = true}) async {
  if (!pushListo) return 'Firebase no ha arrancado:\n$errorInicio';
  if (token.isEmpty) return 'No hay sesión iniciada.';
  var paso = 'pedir el permiso';
  try {
    var permiso = '';
    if (pedirPermiso) {
      final p = await FirebaseMessaging.instance.requestPermission();
      permiso = p.authorizationStatus == AuthorizationStatus.authorized ? 'Permiso: concedido\n' : 'Permiso: NO concedido\n';
    }
    paso = 'obtener el identificador de Google';
    final t = await FirebaseMessaging.instance.getToken().timeout(const Duration(seconds: 30));
    if (t == null) return '${permiso}Google no ha dado identificador a este móvil.';
    paso = 'registrarlo en el servidor';
    await api('POST', 'push/register', {'token': t});
    return '${permiso}Este móvil ha quedado registrado como "$yo".';
  } catch (e) {
    return 'Fallo al $paso:\n$e';
  }
}

// Al cerrar sesión este móvil deja de recibir avisos
Future<void> borrarPush() async {
  if (!pushListo) return;
  try {
    await FirebaseMessaging.instance.deleteToken();
  } catch (_) {}
}
