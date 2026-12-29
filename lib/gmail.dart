import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'google.dart';
import 'main.dart';

// ---------- Correos sin leer de Gmail en la barra de contactos ----------
// Solo pide permiso sobre las etiquetas: no puede leer el contenido de los correos.
const _permisos = ['https://www.googleapis.com/auth/gmail.labels'];

class IconoGmail extends StatefulWidget {
  final double k;
  final Future<void> Function() abrir;
  const IconoGmail(this.k, this.abrir, {super.key});
  @override
  State<IconoGmail> createState() => _IconoGmail();
}

class _IconoGmail extends State<IconoGmail> with WidgetsBindingObserver {
  int? sinLeer;
  Timer? reloj;
  bool ocupado = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reloj = Timer.periodic(const Duration(minutes: 1), (_) => contar());
    contar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    reloj?.cancel();
    super.dispose();
  }

  // Al volver de Gmail se actualiza el número
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) contar();
  }

  Future<http.Response> _pedir(String t) => http.get(
      Uri.parse('https://gmail.googleapis.com/gmail/v1/users/me/labels/INBOX'),
      headers: {'Authorization': 'Bearer $t'}).timeout(const Duration(seconds: 20));

  // Con preguntar = true puede abrir la ventana de permiso de Google
  Future<void> contar({bool preguntar = false}) async {
    if (ocupado) return;
    ocupado = true;
    try {
      final p = await SharedPreferences.getInstance();
      if (!preguntar && p.getBool('gmail') != true) return;
      await prepararGoogle();
      final c = GoogleSignIn.instance.authorizationClient;
      var a = await c.authorizationForScopes(_permisos);
      if (a == null && preguntar) a = await c.authorizeScopes(_permisos);
      if (a == null) return;
      var r = await _pedir(a.accessToken);
      if (r.statusCode == 401) {
        // El permiso guardado caducó: se pide otro sin molestar
        await c.clearAuthorizationToken(accessToken: a.accessToken);
        a = await c.authorizationForScopes(_permisos);
        if (a == null) return;
        r = await _pedir(a.accessToken);
      }
      if (r.statusCode != 200) throw 'Gmail respondió ${r.statusCode}. ¿Está activada la Gmail API?';
      await p.setBool('gmail', true);
      final n = jsonDecode(r.body)['threadsUnread'] as int? ?? 0;
      if (mounted) setState(() => sinLeer = n);
    } catch (e) {
      if (preguntar && mounted) aviso(context, e);
    } finally {
      ocupado = false;
    }
  }

  Future<void> tocar() async {
    // La primera vez pide el permiso; después abre Gmail directamente
    if (sinLeer == null) await contar(preguntar: true);
    await widget.abrir();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.k;
    final n = sinLeer;
    return InkWell(
      onTap: tocar,
      child: Row(children: [
        SizedBox(width: 52 * k, height: 52 * k, child: Image.asset('assets/imagenes/ic_gmail_barra.png', fit: BoxFit.contain)),
        SizedBox(width: 6 * k),
        Flexible(
          child: Text('(${n ?? '?'})',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(fontSize: 28 * k, color: const Color(0xFF0B2A47), fontWeight: (n ?? 0) > 0 ? FontWeight.bold : FontWeight.normal)),
        ),
      ]),
    );
  }
}
