import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';

// GIFs y stickers de GIPHY. Devuelve {path, name} del elegido, ya descargado.
class PantallaGifs extends StatefulWidget {
  const PantallaGifs({super.key});
  @override
  State<PantallaGifs> createState() => _PantallaGifs();
}

class _PantallaGifs extends State<PantallaGifs> {
  final buscar = TextEditingController();
  Timer? espera;
  String tipo = 'gifs';
  List lista = [];
  bool cargando = true, bajando = false;
  String error = '';
  int pedido = 0, pagina = 0;
  bool hayMas = true, pidiendoMas = false;
  final rollo = ScrollController();

  @override
  void initState() {
    super.initState();
    rollo.addListener(() {
      if (rollo.position.extentAfter < 400) cargarMas();
    });
    cargar();
  }

  @override
  void dispose() {
    espera?.cancel();
    buscar.dispose();
    rollo.dispose();
    super.dispose();
  }

  Future<void> cargar() async {
    final n = ++pedido;
    pagina = 0;
    hayMas = true;
    pidiendoMas = false;
    if (rollo.hasClients) rollo.jumpTo(0);
    setState(() {
      lista = [];
      cargando = true;
      error = '';
    });
    try {
      final r = await api('GET', 'gifs?tipo=$tipo&q=${Uri.encodeQueryComponent(buscar.text.trim())}');
      if (mounted && n == pedido) setState(() => lista = r as List);
    } catch (e) {
      if (mounted && n == pedido) {
        setState(() {
          lista = [];
          error = '$e';
        });
      }
    }
    if (mounted && n == pedido) setState(() => cargando = false);
  }

  // Al llegar cerca del final, pide otros 30
  Future<void> cargarMas() async {
    if (cargando || pidiendoMas || !hayMas || lista.isEmpty) return;
    final n = pedido;
    setState(() => pidiendoMas = true);
    try {
      final r = await api('GET', 'gifs?tipo=$tipo&q=${Uri.encodeQueryComponent(buscar.text.trim())}&pagina=${pagina + 1}') as List;
      if (!mounted || n != pedido) return;
      pagina++;
      final vistos = {for (final g in lista) g['id']};
      final nuevos = r.where((g) => !vistos.contains(g['id'])).toList();
      hayMas = nuevos.isNotEmpty;
      lista = [...lista, ...nuevos];
    } catch (e) {
      if (!mounted || n != pedido) return;
      hayMas = false;
      aviso(context, e);
    }
    setState(() => pidiendoMas = false);
  }

  Future<void> elegir(Map g) async {
    if (bajando) return;
    setState(() => bajando = true);
    try {
      final r = await http.get(Uri.parse(g['url'])).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw 'No se pudo descargar.';
      final dir = Directory('${Directory.systemTemp.path}/msn');
      await dir.create(recursive: true);
      final nombre = '${tipo == 'stickers' ? 'sticker' : 'gif'}_${g['id']}.gif';
      final f = File('${dir.path}/$nombre');
      await f.writeAsBytes(r.bodyBytes);
      if (mounted) Navigator.pop(context, <String, String>{'path': f.path, 'name': nombre});
    } catch (e) {
      if (mounted) {
        setState(() => bajando = false);
        aviso(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('GIFs y stickers')),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: buscar,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar...', border: OutlineInputBorder(), isDense: true),
                onChanged: (_) {
                  // Espera a que dejes de escribir, para no gastar búsquedas
                  espera?.cancel();
                  espera = Timer(const Duration(milliseconds: 900), cargar);
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final t in const [('gifs', 'GIFs'), ('stickers', 'Stickers')])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ChoiceChip(
                    label: Text(t.$2),
                    selected: tipo == t.$1,
                    onSelected: (_) {
                      espera?.cancel();
                      tipo = t.$1;
                      cargar();
                    },
                  ),
                ),
            ]),
            if (cargando || bajando || pidiendoMas) const LinearProgressIndicator(),
            Expanded(
              child: error.isNotEmpty
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error, textAlign: TextAlign.center)))
                  : GridView.count(
                      controller: rollo,
                      crossAxisCount: 3,
                      padding: const EdgeInsets.all(6),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      children: [
                        for (final g in lista)
                          InkWell(
                            onTap: () => elegir(g as Map),
                            child: Image.network(g['mini'], fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
                          ),
                      ],
                    ),
            ),
            const Padding(padding: EdgeInsets.all(6), child: Text('Powered By GIPHY', style: TextStyle(fontSize: 12, color: Colors.black54))),
          ]),
        ),
      );
}
