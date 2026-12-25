import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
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
  // Se guardan 1 hora para no gastar el cupo de GIPHY
  static final guardado = <String, (DateTime, List, int)>{};

  Future<void> completar(int n, String t) async {
    while (mounted && n == pedido && hayMas && lista.isNotEmpty && lista.length < 300) {
      if (pidiendoMas) {
        await Future.delayed(const Duration(milliseconds: 300));
      } else {
        await cargarMas();
      }
    }
    if (mounted && n == pedido && lista.length >= 300) guardado[t] = (DateTime.now(), lista, pagina);
  }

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
    final c = guardado[tipo];
    if (buscar.text.trim().isEmpty && c != null && DateTime.now().difference(c.$1).inMinutes < 60) {
      setState(() {
        lista = c.$2;
        pagina = c.$3;
        cargando = false;
      });
      return;
    }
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
    if (mounted && n == pedido) {
      setState(() => cargando = false);
      if (buscar.text.trim().isEmpty) completar(n, tipo);
    }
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
                            child: GifAnimado(g['mini'], key: ValueKey(g['mini']), width: 130),
                          ),
                      ],
                    ),
            ),
            const Padding(padding: EdgeInsets.all(6), child: Text('Powered By GIPHY', style: TextStyle(fontSize: 12, color: Colors.black54))),
          ]),
        ),
      );
}

// Anima el GIF por su cuenta, aunque el móvil tenga las animaciones quitadas
class GifAnimado extends StatefulWidget {
  final String url;
  final Map<String, String>? headers;
  final double width;
  const GifAnimado(this.url, {super.key, this.headers, required this.width});
  @override
  State<GifAnimado> createState() => _GifAnimado();
}

class _GifAnimado extends State<GifAnimado> {
  static final memoria = <String, Uint8List>{};
  ui.Image? cuadro;
  bool fallo = false;
  int turno = 0;

  @override
  void initState() {
    super.initState();
    animar();
  }

  @override
  void didUpdateWidget(GifAnimado antes) {
    super.didUpdateWidget(antes);
    if (antes.url != widget.url) {
      cuadro?.dispose();
      cuadro = null;
      fallo = false;
      animar();
    }
  }

  Future<void> animar() async {
    final n = ++turno;
    ui.Codec? codec;
    try {
      var datos = memoria[widget.url];
      if (datos == null) {
        final r = await http.get(Uri.parse(widget.url), headers: widget.headers).timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) throw 'error';
        datos = r.bodyBytes;
        if (memoria.length >= 40) memoria.remove(memoria.keys.first);
        memoria[widget.url] = datos;
      }
      codec = await ui.instantiateImageCodec(datos, targetWidth: (widget.width * 2).round(), allowUpscaling: false);
      while (mounted && n == turno) {
        final f = await codec.getNextFrame();
        if (!mounted || n != turno) {
          f.image.dispose();
          break;
        }
        final viejo = cuadro;
        setState(() => cuadro = f.image);
        viejo?.dispose();
        if (codec.frameCount == 1) break;
        await Future.delayed(f.duration.inMilliseconds < 20 ? const Duration(milliseconds: 100) : f.duration);
      }
    } catch (_) {
      if (mounted && n == turno) setState(() => fallo = true);
    }
    codec?.dispose();
  }

  @override
  void dispose() {
    turno++;
    cuadro?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => fallo
      ? const Icon(Icons.broken_image, size: 48)
      : cuadro == null
          ? SizedBox(width: widget.width, height: widget.width * .6, child: const Center(child: CircularProgressIndicator()))
          : RawImage(image: cuadro, width: widget.width, fit: BoxFit.contain);
}
