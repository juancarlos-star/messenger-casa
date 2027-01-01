// Mensajes destacados (se guardan en este móvil, separados por usuario)
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

String get _clave => 'destacados_$yo';

Future<List<Map<String, dynamic>>> _leer() async {
  final t = (await SharedPreferences.getInstance()).getString(_clave);
  if (t == null) return [];
  return [for (final x in jsonDecode(t) as List) Map<String, dynamic>.from(x as Map)];
}

Future<void> _guardar(List<Map<String, dynamic>> l) async =>
    (await SharedPreferences.getInstance()).setString(_clave, jsonEncode(l));

Future<void> destacarMensaje(BuildContext context, Map m, String chat, String texto) async {
  final l = await _leer();
  final ya = l.any((x) => x['id'] == m['id']);
  if (!ya) {
    l.insert(0, {'id': m['id'], 'chat': chat, 'de': m['from'], 'texto': texto, 'fecha': m['created_at']});
    await _guardar(l);
  }
  if (context.mounted) aviso(context, ya ? 'Ya estaba destacado' : '⭐ Mensaje destacado');
}

class PantallaDestacados extends StatefulWidget {
  const PantallaDestacados({super.key});
  @override
  State<PantallaDestacados> createState() => _Destacados();
}

class _Destacados extends State<PantallaDestacados> {
  List<Map<String, dynamic>>? lista;

  @override
  void initState() {
    super.initState();
    _leer().then((l) {
      if (mounted) setState(() => lista = l);
    });
  }

  String _fecha(dynamic ms) {
    if (ms is! int) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l = lista;
    return Scaffold(
      appBar: AppBar(title: const Text('Mensajes destacados')),
      body: l == null
          ? const Center(child: CircularProgressIndicator())
          : l.isEmpty
              ? const Center(child: Text('Mantén pulsado un mensaje y elige «Destacar».'))
              : ListView.separated(
                  itemCount: l.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) => ListTile(
                    leading: const Icon(Icons.star, color: Colors.amber),
                    title: Text('${l[i]['texto']}'),
                    subtitle: Text('Chat: ${l[i]['chat']} · de ${l[i]['de']} · ${_fecha(l[i]['fecha'])}'),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: '${l[i]['texto']}'));
                      aviso(context, 'Texto copiado');
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        setState(() => l.removeAt(i));
                        await _guardar(l);
                      },
                    ),
                  ),
                ),
    );
  }
}
