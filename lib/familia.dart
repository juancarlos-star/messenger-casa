// Carpeta de documentos y Horario semanal (guardados en el NAS).
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'main.dart';

const _categorias = ['Autorizaciones', 'Horarios', 'Recetas', 'Otros'];
const _dias = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Devuelve el usuario elegido, '' para nadie o null si se cierra sin elegir.
Future<String?> _elegir(BuildContext context) async {
  final cs = await misAmigos();
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    builder: (d) => SimpleDialog(title: const Text('¿Con quién compartir?'), children: [
      SimpleDialogOption(onPressed: () => Navigator.pop(d, ''), child: const Text('Solo yo')),
      for (final c in cs) SimpleDialogOption(onPressed: () => Navigator.pop(d, '${c['username']}'), child: Text('${c['display_name']}')),
    ]),
  );
}

class Documentos extends StatefulWidget {
  const Documentos({super.key});
  @override
  State<Documentos> createState() => _Documentos();
}

class _Documentos extends State<Documentos> {
  List docs = [];
  String categoria = _categorias.first;

  @override
  void initState() {
    super.initState();
    hacer(() async {});
  }

  /// Hace la acción y vuelve a cargar la lista.
  Future<void> hacer(Future<void> Function() accion) async {
    try {
      await accion();
      await misAmigos();
      final l = await api('GET', 'documentos') as List;
      if (mounted) setState(() => docs = l);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> anadir() => hacer(() async {
        final r = await sinSonido(() => FilePicker.platform.pickFiles());
        final f = r?.files.single;
        if (f?.path == null || !mounted) return;
        final con = await _elegir(context);
        if (con == null) return;
        await subirArchivo('POST', 'documentos', f!.path!, f.name, {'categoria': categoria, 'con': con});
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Carpeta de documentos')),
        floatingActionButton: FloatingActionButton(onPressed: anadir, child: const Icon(Icons.add)),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            Wrap(spacing: 8, children: [
              for (final c in _categorias) ChoiceChip(label: Text(c), selected: c == categoria, onSelected: (_) => setState(() => categoria = c)),
            ]),
            for (final d in docs.where((d) => d['categoria'] == categoria))
              ListTile(
                leading: const Icon(Icons.description),
                title: Text('${d['nombre']}'),
                subtitle: Text(d['username'] == yo ? (d['con'] == null ? 'Solo tú' : 'Compartido con ${nombreDe(d['con'])}') : 'De ${nombreDe(d['username'])}'),
                onTap: () => hacer(() async {
                  final ruta = await bajar({'url': '/api/documentos/archivo/${d['id']}', 'name': d['nombre'], 'size': d['size']});
                  await sinSonido(() => OpenFilex.open(ruta));
                }),
                trailing: d['username'] != yo
                    ? null
                    : IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => hacer(() async => await api('DELETE', 'documentos/${d['id']}'))),
              ),
          ]),
        ),
      );
}

class Horario extends StatefulWidget {
  const Horario({super.key});
  @override
  State<Horario> createState() => _Horario();
}

class _Horario extends State<Horario> {
  List horarios = [];
  Map mio = {};
  String con = '';

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final l = await api('GET', 'horarios') as List;
      if (!mounted) return;
      setState(() {
        horarios = l;
        for (final h in l.where((h) => h['username'] == yo)) {
          mio = jsonDecode(h['datos'] as String) as Map;
          con = '${h['con'] ?? ''}';
        }
      });
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> guardar() async {
    try {
      await api('POST', 'horarios', {'con': con, 'datos': mio});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> editar(String dia) async {
    final c = TextEditingController(text: '${mio[dia] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(dia),
        content: TextField(controller: c, maxLines: 4, decoration: const InputDecoration(hintText: '9:00-14:00 clase\n17:00 fútbol')),
        actions: [TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar'))],
      ),
    );
    if (ok != true) return;
    mio[dia] = c.text.trim();
    await guardar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Horario semanal'), actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () async {
              final e = await _elegir(context);
              if (e == null) return;
              con = e;
              await guardar();
            },
          ),
        ]),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            Text(con.isEmpty ? 'Mi horario (solo yo)' : 'Mi horario (compartido con $con)', style: const TextStyle(fontWeight: FontWeight.bold)),
            for (final d in _dias) ListTile(title: Text(d), subtitle: Text('${mio[d] ?? ''}'), trailing: const Icon(Icons.edit), onTap: () => editar(d)),
            for (final h in horarios.where((h) => h['username'] != yo)) ...[
              const Divider(),
              Text('Horario de ${h['username']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              for (final d in _dias)
                ListTile(title: Text(d), subtitle: Text('${(jsonDecode(h['datos'] as String) as Map)[d] ?? ''}')),
            ],
          ]),
        ),
      );
}
