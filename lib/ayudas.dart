// Lector en voz alta y Guardar para después.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'divertido.dart' show p;
import 'main.dart';

final _voz = FlutterTts();

Future<void> leer(String texto) async {
  try {
    await _voz.setLanguage('es-ES');
    await _voz.speak(texto);
  } catch (_) {} // el móvil no tiene voz instalada
}

List _guardados() => jsonDecode(p.getString('guardados') ?? '[]') as List;
Future<void> _grabar(List l) => p.setString('guardados', jsonEncode(l));

Timer? _reloj;

/// Revisa cada minuto si toca recordar algo (con la app abierta o en segundo plano).
void iniciarGuardados() {
  _reloj?.cancel();
  _reloj = Timer.periodic(const Duration(minutes: 1), (_) async {
    final l = _guardados();
    var cambio = false;
    for (final g in l) {
      if (g['avisado'] == true || (g['cuando'] as int) > DateTime.now().millisecondsSinceEpoch) continue;
      try {
        await nativo.invokeMethod('emergente', {'usuario': '${g['de']}', 'chat': '${g['chat']}', 'texto': 'Recordatorio: ${g['texto']}'});
        g['avisado'] = true;
        cambio = true;
      } catch (_) {} // se reintenta en el siguiente minuto
    }
    if (cambio) await _grabar(l);
  });
}

Future<void> guardarParaDespues(BuildContext context, Map m) async {
  final minutos = await showDialog<int>(
    context: context,
    builder: (d) => SimpleDialog(title: const Text('Recordármelo en...'), children: [
      for (final o in const [('15 minutos', 15), ('1 hora', 60), ('3 horas', 180), ('Mañana a esta hora', 1440)])
        SimpleDialogOption(onPressed: () => Navigator.pop(d, o.$2), child: Text(o.$1)),
    ]),
  );
  if (minutos == null) return;
  final texto = '${m['text'] ?? ''}';
  await _grabar(_guardados()
    ..add({
      'texto': texto.isEmpty ? 'Un archivo' : texto,
      'de': '${m['from']}',
      'chat': '${m['group'] ?? m['from']}',
      'cuando': DateTime.now().add(Duration(minutes: minutos)).millisecondsSinceEpoch,
    }));
  if (context.mounted) aviso(context, 'Guardado.');
}

class Guardados extends StatefulWidget {
  const Guardados({super.key});
  @override
  State<Guardados> createState() => _Guardados();
}

class _Guardados extends State<Guardados> {
  String _hora(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String n(int v) => v.toString().padLeft(2, '0');
    return '${n(d.day)}/${n(d.month)} ${n(d.hour)}:${n(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = _guardados();
    return Scaffold(
      appBar: AppBar(title: const Text('Guardar para después')),
      body: SafeArea(
        child: ListView(children: [
          if (l.isEmpty) const ListTile(title: Text('Mantén pulsado un mensaje y elige "Guardar para después".')),
          for (var i = 0; i < l.length; i++)
            ListTile(
              title: Text('${l[i]['texto']}'),
              subtitle: Text('${nombreDe(l[i]['de'])} · ${_hora(l[i]['cuando'] as int)}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await _grabar(l..removeAt(i));
                  if (mounted) setState(() {});
                },
              ),
            ),
        ]),
      ),
    );
  }
}

class Lector extends StatefulWidget {
  const Lector({super.key});
  @override
  State<Lector> createState() => _Lector();
}

class _Lector extends State<Lector> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Lector en voz alta')),
        body: SafeArea(
          child: ListView(children: [
            SwitchListTile(
              title: const Text('Leer los mensajes que llegan'),
              subtitle: const Text('Solo con el chat abierto'),
              value: p.getBool('lector') ?? false,
              onChanged: (v) async {
                await p.setBool('lector', v);
                if (!v) await _voz.stop();
                if (mounted) setState(() {});
              },
            ),
            ListTile(title: const Text('Probar la voz'), leading: const Icon(Icons.volume_up), onTap: () => leer('Hola, así sonarán tus mensajes')),
          ]),
        ),
      );
}
