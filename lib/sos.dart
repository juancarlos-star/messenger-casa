// Botón SOS: aviso, ubicación en directo y 30 segundos de audio.
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'divertido.dart' show p;
import 'main.dart';

const marcaSos = '📍 SOS';

/// En el móvil que lo recibe: la alarma suena varias veces.
void alarmaSos() {
  var veces = 0;
  sonarZumbido();
  Timer.periodic(const Duration(seconds: 2), (t) {
    sonarZumbido();
    if (++veces >= 9) t.cancel();
  });
}

class Sos extends StatefulWidget {
  const Sos({super.key});
  @override
  State<Sos> createState() => _Sos();
}

class _Sos extends State<Sos> {
  List contactos = [];
  String? destino = p.getString('sos_contacto');
  String estado = '';
  bool enviando = false;

  @override
  void initState() {
    super.initState();
    misAmigos().then((c) {
      if (!mounted) return;
      setState(() {
        contactos = c;
        if (!c.any((x) => x['username'] == destino)) destino = null;
      });
    }).catchError((e) {
      if (mounted) setState(() => estado = 'Sin conexión: $e');
    });
  }

  void paso(String s) {
    if (mounted) setState(() => estado = '$estado\n$s');
  }

  Future<void> enviar() async {
    final para = destino;
    if (enviando) return;
    if (para == null) return paso('Elige primero a quién avisar.');
    setState(() {
      enviando = true;
      estado = 'Enviando SOS...';
    });
    try {
      // 1. El aviso sale primero, aunque falle lo demás
      final m = await api('POST', 'messages/$para', {'text': '$marcaSos - ¡Necesito ayuda!'});
      paso('Aviso enviado.');
      // 2. Ubicación en directo durante 15 minutos
      try {
        if (!(await sinSonido(() => Permission.locationWhenInUse.request())).isGranted) throw 'sin permiso';
        await api('POST', 'msg/${m['id']}/ubicacion', {'minutos': 15});
        final ok = await nativo.invokeMethod('ubicacion_iniciar',
            {'url': 'https://$host/api/msg/${m['id']}/ubicacion', 'token': token, 'minutos': 15});
        paso(ok == true ? 'Ubicación en directo activada.' : 'No se pudo activar la ubicación.');
      } catch (_) {
        paso('No se pudo enviar la ubicación.');
      }
      // 3. 30 segundos de audio
      final grabador = AudioRecorder();
      try {
        if (!await sinSonido(() => grabador.hasPermission())) throw 'sin permiso';
        final ruta = '${Directory.systemTemp.path}/sos_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await grabador.start(const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1), path: ruta);
        paso('Grabando 30 segundos...');
        await Future.delayed(const Duration(seconds: 30));
        await grabador.stop();
        await subirArchivo('POST', 'messages/$para', ruta, 'nota_de_voz.m4a', {'text': ''});
        paso('Audio enviado.');
      } catch (_) {
        paso('No se pudo enviar el audio.');
      } finally {
        await grabador.dispose();
      }
    } catch (e) {
      paso('NO SE ENVIÓ EL SOS: $e. Llama al 112.');
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Botón SOS')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Avisar a:'),
            for (final c in contactos)
              ListTile(
                title: Text('${c['display_name']}'),
                trailing: destino == c['username'] ? const Icon(Icons.check, color: Colors.green) : null,
                onTap: () async {
                  await p.setString('sos_contacto', '${c['username']}');
                  if (mounted) setState(() => destino = '${c['username']}');
                },
              ),
            const SizedBox(height: 24),
            Center(
              child: GestureDetector(
                onLongPress: enviar,
                child: CircleAvatar(
                  radius: 90,
                  backgroundColor: enviando ? Colors.grey : Colors.red,
                  child: const Text('SOS', style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Mantén pulsado. En una emergencia real, llama al 112.', textAlign: TextAlign.center),
            Text(estado, textAlign: TextAlign.center),
          ]),
        ),
      );
}
