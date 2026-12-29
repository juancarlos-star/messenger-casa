import 'notas.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';

// Lista de la compra y calendario de la familia
class Casa extends StatefulWidget {
  const Casa({super.key});
  @override
  State<Casa> createState() => _Casa();
}

class _Casa extends State<Casa> {
  List compra = [], agenda = [];
  final nuevo = TextEditingController();
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = eventos.stream.listen((e) {
      if (e['type'] == 'casa' || e['type'] == 'hello') cargar();
    });
    cargar();
  }

  @override
  void dispose() {
    sub?.cancel();
    nuevo.dispose();
    super.dispose();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'casa');
      if (mounted) setState(() {
        compra = r['compra'];
        agenda = r['agenda'];
      });
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<bool> hacer(String metodo, String ruta, [Map? datos]) async {
    try {
      await api(metodo, ruta, datos);
      await cargar();
      return true;
    } catch (e) {
      if (mounted) aviso(context, e);
      return false;
    }
  }

  Future<void> anadir() async {
    final t = nuevo.text.trim();
    if (t.isEmpty) return;
    nuevo.clear();
    if (!await hacer('POST', 'casa/compra', {'texto': t}) && mounted) nuevo.text = t;
  }

  Future<void> nuevaCita() async {
    var titulo = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva cita'),
        content: TextField(onChanged: (v) => titulo = v, decoration: const InputDecoration(hintText: '¿Qué es?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Elegir día y hora')),
        ],
      ),
    );
    if (ok != true || titulo.trim().isEmpty || !mounted) return;
    final hoy = DateTime.now();
    final dia = await showDatePicker(context: context, initialDate: hoy, firstDate: hoy, lastDate: DateTime(hoy.year + 3));
    if (dia == null || !mounted) return;
    final hora = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (hora == null) return;
    final cuando = DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
    await hacer('POST', 'casa/agenda', {'titulo': titulo.trim(), 'cuando': cuando.millisecondsSinceEpoch});
  }

  String fecha(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}/${d.year} · ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget vistaCompra() => Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: nuevo,
            onSubmitted: (_) => anadir(),
            decoration: InputDecoration(hintText: 'Añadir a la lista', suffixIcon: IconButton(icon: const Icon(Icons.add_circle), onPressed: anadir)),
          ),
        ),
        Expanded(
          child: ListView(children: [
            for (final c in compra)
              CheckboxListTile(
                value: c['hecho'] == 1,
                title: Text('${c['texto']}', style: TextStyle(decoration: c['hecho'] == 1 ? TextDecoration.lineThrough : null)),
                subtitle: Text('${c['por']}'),
                onChanged: (v) => hacer('PUT', 'casa/compra/${c['id']}', {'hecho': v == true}),
              ),
          ]),
        ),
        if (compra.any((c) => c['hecho'] == 1)) TextButton(onPressed: () => hacer('DELETE', 'casa/compra'), child: const Text('Quitar lo comprado')),
      ]);

  Widget vistaAgenda() => Column(children: [
        Expanded(
          child: agenda.isEmpty
              ? const Center(child: Text('No hay citas'))
              : ListView(children: [
                  for (final c in agenda)
                    ListTile(
                      leading: const Icon(Icons.event),
                      title: Text('${c['titulo']}'),
                      subtitle: Text('${fecha(c['cuando'])} · ${c['por']}'),
                      trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => hacer('DELETE', 'casa/agenda/${c['id']}')),
                    ),
                ]),
        ),
        Padding(padding: const EdgeInsets.all(8), child: FilledButton.icon(onPressed: nuevaCita, icon: const Icon(Icons.add), label: const Text('Nueva cita'))),
      ]);

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(title: const Text('Compra y citas'), actions: [TextButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Notas())), icon: const Icon(Icons.note_alt_outlined), label: const Text('Mis notas'))], bottom: const TabBar(tabs: [Tab(text: 'Compra'), Tab(text: 'Citas')])),
          body: SafeArea(child: TabBarView(children: [vistaCompra(), vistaAgenda()])),
        ),
      );
}
