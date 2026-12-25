// Foto a pegatina y Paga y ahorro (todo en el móvil).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'divertido.dart' show p;
import 'main.dart';

class Pegatina extends StatefulWidget {
  const Pegatina({super.key});
  @override
  State<Pegatina> createState() => _Pegatina();
}

class _Pegatina extends State<Pegatina> {
  final marco = GlobalKey();
  String? foto;
  bool enviando = false;

  Future<void> elegir() async {
    final x = await sinSonido(() => ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600));
    if (x != null && mounted) setState(() => foto = x.path);
  }

  Future<void> enviar() async {
    setState(() => enviando = true);
    try {
      // Se captura antes de abrir el diálogo, tal como se ve en el círculo
      final dibujo = await (marco.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
      final png = await dibujo.toByteData(format: ui.ImageByteFormat.png);
      final archivo = File('${Directory.systemTemp.path}/pegatina_${DateTime.now().millisecondsSinceEpoch}.png');
      await archivo.writeAsBytes(png!.buffer.asUint8List());
      final cs = await api('GET', 'contacts') as List;
      if (!mounted) return;
      final c = await showDialog<Map>(
        context: context,
        builder: (d) => SimpleDialog(title: const Text('Enviar a...'), children: [
          for (final x in cs) SimpleDialogOption(onPressed: () => Navigator.pop(d, x as Map), child: Text('${x['display_name']}')),
        ]),
      );
      if (c != null) {
        await subirArchivo('POST', 'messages/${c['username']}', archivo.path, 'pegatina.png', {'text': ''});
        if (mounted) aviso(context, 'Pegatina enviada.');
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Foto a pegatina')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Column(children: [
                if (foto != null) ...[
                  const Text('Mueve y amplía con dos dedos hasta encuadrar la cara'),
                  const SizedBox(height: 12),
                  DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.blue)),
                    child: RepaintBoundary(
                      key: marco,
                      child: ClipOval(
                        child: SizedBox(
                          width: 280,
                          height: 280,
                          child: InteractiveViewer(
                            minScale: .5,
                            maxScale: 8,
                            boundaryMargin: const EdgeInsets.all(280),
                            child: Image.file(File(foto!), fit: BoxFit.contain),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: enviando ? null : enviar, child: const Text('Enviar pegatina')),
                ],
                TextButton(onPressed: elegir, child: const Text('Elegir foto')),
              ]),
            ),
          ),
        ),
      );
}

class Paga extends StatefulWidget {
  const Paga({super.key});
  @override
  State<Paga> createState() => _Paga();
}

class _Paga extends State<Paga> {
  List movs = jsonDecode(p.getString('paga') ?? '[]') as List;
  int meta = p.getInt('paga_meta') ?? 0; // en céntimos

  String euros(int c) => '${(c / 100).toStringAsFixed(2).replaceAll('.', ',')} €';

  Future<void> guardar() async {
    await p.setString('paga', jsonEncode(movs));
    await p.setInt('paga_meta', meta);
    if (mounted) setState(() {});
  }

  /// signo: 1 paga, -1 gasto, 0 meta de ahorro
  Future<void> pedir(String titulo, int signo) async {
    final concepto = TextEditingController(), cantidad = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titulo),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (signo != 0) TextField(controller: concepto, decoration: const InputDecoration(labelText: 'Concepto')),
          TextField(controller: cantidad, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cantidad en €')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar'))],
      ),
    );
    if (ok != true) return;
    final n = double.tryParse(cantidad.text.trim().replaceAll(',', '.'));
    if (n == null || n <= 0) {
      if (mounted) aviso(context, 'Escribe una cantidad válida.');
      return;
    }
    final c = (n * 100).round();
    if (signo == 0) {
      meta = c;
    } else {
      movs.insert(0, {'t': concepto.text.trim().isEmpty ? titulo : concepto.text.trim(), 'c': c * signo});
    }
    await guardar();
  }

  @override
  Widget build(BuildContext context) {
    final saldo = movs.fold<int>(0, (s, m) => s + (m['c'] as int));
    return Scaffold(
      appBar: AppBar(title: const Text('Paga y ahorro')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text('Saldo: ${euros(saldo)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          if (meta > 0) ...[
            LinearProgressIndicator(value: (saldo / meta).clamp(0.0, 1.0).toDouble(), minHeight: 10),
            Text('Meta: ${euros(meta)}', textAlign: TextAlign.center),
          ],
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            FilledButton(onPressed: () => pedir('Paga', 1), child: const Text('+ Paga')),
            FilledButton(onPressed: () => pedir('Gasto', -1), child: const Text('- Gasto')),
            OutlinedButton(onPressed: () => pedir('Meta de ahorro', 0), child: const Text('Meta')),
          ]),
          for (var i = 0; i < movs.length; i++)
            ListTile(
              title: Text('${movs[i]['t']}'),
              subtitle: Text(euros(movs[i]['c'] as int)),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    movs.removeAt(i);
                    guardar();
                  }),
            ),
        ]),
      ),
    );
  }
}
