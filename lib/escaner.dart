// Escáner de documentos: detecta el papel, lo endereza y lo envía como PDF.
import 'package:flutter/material.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'main.dart';

class Escaner extends StatefulWidget {
  const Escaner({super.key});
  @override
  State<Escaner> createState() => _Escaner();
}

class _Escaner extends State<Escaner> {
  String? pdf;
  int paginas = 0;
  bool ocupado = false;
  final nombre = TextEditingController(text: 'documento');

  Future<void> escanear() async {
    final lector = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.pdf},
        mode: ScannerMode.full,
        pageLimit: 10,
        isGalleryImport: true,
      ),
    );
    try {
      final r = await sinSonido(() => lector.scanDocument());
      final d = r.pdf;
      if (d != null && mounted) {
        setState(() {
          pdf = Uri.parse(d.uri).toFilePath();
          paginas = d.pageCount;
        });
      }
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo escanear (o lo has cancelado).');
    } finally {
      await lector.close();
    }
  }

  Future<void> enviar() async {
    setState(() => ocupado = true);
    try {
      final cs = await api('GET', 'contacts') as List;
      if (!mounted) return;
      final c = await showDialog<Map>(
        context: context,
        builder: (d) => SimpleDialog(title: const Text('Enviar a...'), children: [
          for (final x in cs) SimpleDialogOption(onPressed: () => Navigator.pop(d, x as Map), child: Text('${x['display_name']}')),
        ]),
      );
      if (c != null) {
        final n = nombre.text.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
        await subirArchivo('POST', 'messages/${c['username']}', pdf!, '${n.isEmpty ? 'documento' : n}.pdf', {'text': ''});
        if (mounted) aviso(context, 'Documento enviado.');
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Escáner a PDF')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            FilledButton.icon(onPressed: escanear, icon: const Icon(Icons.document_scanner), label: const Text('Escanear documento')),
            if (pdf != null) ...[
              const SizedBox(height: 16),
              Text('PDF listo: $paginas página(s)'),
              TextField(controller: nombre, decoration: const InputDecoration(labelText: 'Nombre del documento')),
              const SizedBox(height: 12),
              FilledButton(onPressed: ocupado ? null : enviar, child: const Text('Enviar')),
            ],
          ]),
        ),
      );
}
