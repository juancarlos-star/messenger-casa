import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'main.dart';

// Notificaciones con la app cerrada (Firebase Cloud Messaging).
// Android muestra la notificación solo; aquí únicamente registramos el móvil.
bool pushListo = false;

Future<void> iniciarPush() async {
  try {
    await Firebase.initializeApp();
    pushListo = true;
    FirebaseMessaging.instance.onTokenRefresh.listen((_) => registrarPush());
  } catch (_) {
    // Falta google-services.json: la app funciona igual, pero sin avisos.
  }
}

// Pide permiso y envía al servidor el identificador de este móvil
Future<void> registrarPush() async {
  if (!pushListo || token.isEmpty) return;
  try {
    await FirebaseMessaging.instance.requestPermission();
    final t = await FirebaseMessaging.instance.getToken();
    if (t != null) await api('POST', 'push/register', {'token': t});
  } catch (_) {}
}

// Al cerrar sesión este móvil deja de recibir avisos
Future<void> borrarPush() async {
  if (!pushListo) return;
  try {
    await FirebaseMessaging.instance.deleteToken();
  } catch (_) {}
}
