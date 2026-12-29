import 'package:google_sign_in/google_sign_in.dart';

// Identificador "web" del proyecto de Firebase (client_type 3 de google-services.json)
const _web = '1053132677678-momp9s2t1h3v1f22vb6b0537a4phmahk.apps.googleusercontent.com';
Future<void>? _inicio;

Future<void> prepararGoogle() => _inicio ??= GoogleSignIn.instance.initialize(serverClientId: _web);

// Abre la ventana de Google y devuelve la prueba de identidad para el servidor
Future<String> tokenGoogle() async {
  await prepararGoogle();
  final cuenta = await GoogleSignIn.instance.authenticate();
  final t = cuenta.authentication.idToken;
  if (t == null) throw 'Google no devolvió tu identificación.';
  return t;
}

Future<void> cerrarGoogle() async {
  try {
    await prepararGoogle();
    await GoogleSignIn.instance.signOut();
  } catch (_) {}
}
