// Escáner de documentos: fotografías el papel, marcas sus esquinas, se endereza y se envía como PDF.
// Hecho solo con Flutter, sin componentes añadidos.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'main.dart';

class _Pagina {
  final int ancho, alto;
  final List<int> datos; // píxeles RGB comprimidos
  _Pagina(this.ancho, this.alto, this.datos);
}

List<int> _comprimir(Uint8List rgba) {
  final rgb = Uint8List(rgba.length ~/ 4 * 3);
  for (var i = 0, j = 0; i < rgba.length; i += 4) {
    rgb[j++] = rgba[i];
    rgb[j++] = rgba[i + 1];
    rgb[j++] = rgba[i + 2];
  }
  return zlib.encode(rgb);
}

/// Recorta el cuadrilátero p (arriba izq., arriba der., abajo der., abajo izq.) y lo deja recto.
Future<_Pagina> _enderezar(ui.Image foto, List<Offset> p) async {
  var ancho = ((p[1] - p[0]).distance + (p[2] - p[3]).distance) / 2;
  var alto = ((p[3] - p[0]).distance + (p[2] - p[1]).distance) / 2;
  final mayor = ancho > alto ? ancho : alto;
  if (mayor > 1800) {
    ancho *= 1800 / mayor;
    alto *= 1800 / mayor;
  }
  final w = ancho.round().clamp(50, 1800), h = alto.round().clamp(50, 1800);

  // Transformación de perspectiva del rectángulo al cuadrilátero
  final dx1 = p[1].dx - p[2].dx, dx2 = p[3].dx - p[2].dx, sx = p[0].dx - p[1].dx + p[2].dx - p[3].dx;
  final dy1 = p[1].dy - p[2].dy, dy2 = p[3].dy - p[2].dy, sy = p[0].dy - p[1].dy + p[2].dy - p[3].dy;
  final den = dx1 * dy2 - dx2 * dy1;
  if (den.abs() < 1e-6) throw 'Separa más las esquinas.';
  final g = (sx * dy2 - dx2 * sy) / den, k = (dx1 * sy - sx * dy1) / den;
  final a = p[1].dx - p[0].dx + g * p[1].dx, b = p[3].dx - p[0].dx + k * p[3].dx;
  final d = p[1].dy - p[0].dy + g * p[1].dy, e = p[3].dy - p[0].dy + k * p[3].dy;

  const n = 30;
  final destino = <Offset>[], origen = <Offset>[];
  final indices = <int>[];
  for (var j = 0; j <= n; j++) {
    for (var i = 0; i <= n; i++) {
      final u = i / n, v = j / n, z = g * u + k * v + 1;
      destino.add(Offset(u * w, v * h));
      origen.add(Offset((a * u + b * v + p[0].dx) / z, (d * u + e * v + p[0].dy) / z));
      if (i < n && j < n) {
        final q = j * (n + 1) + i;
        indices.addAll([q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1]);
      }
    }
  }
  final grabadora = ui.PictureRecorder();
  final lienzo = Canvas(grabadora);
  lienzo.drawColor(Colors.white, BlendMode.src);
  lienzo.drawVertices(
    ui.Vertices(VertexMode.triangles, destino, textureCoordinates: origen, indices: indices),
    BlendMode.srcOver,
    Paint()..shader = ImageShader(foto, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium),
  );
  final imagen = await grabadora.endRecording().toImage(w, h);
  final bytes = await imagen.toByteData(format: ui.ImageByteFormat.rawRgba);
  imagen.dispose();
  return _Pagina(w, h, await compute(_comprimir, bytes!.buffer.asUint8List()));
}

Uint8List _pdf(List<_Pagina> paginas) {
  final salida = BytesBuilder();
  final posiciones = <int>[];
  void texto(String t) => salida.add(latin1.encode(t));
  void objeto(String cuerpo, [List<int>? flujo]) {
    posiciones.add(salida.length);
    texto('${posiciones.length} 0 obj\n$cuerpo\n');
    if (flujo != null) {
      texto('stream\n');
      salida.add(flujo);
      texto('\nendstream\n');
    }
    texto('endobj\n');
  }

  texto('%PDF-1.4\n');
  objeto('<< /Type /Catalog /Pages 2 0 R >>');
  objeto('<< /Type /Pages /Count ${paginas.length} /Kids [${[for (var i = 0; i < paginas.length; i++) '${3 + i * 3} 0 R'].join(' ')}] >>');
  for (var i = 0; i < paginas.length; i++) {
    final p = paginas[i], n = 3 + i * 3;
    final alto = (595 * p.alto / p.ancho).toStringAsFixed(2);
    objeto('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 $alto] /Resources << /XObject << /I ${n + 2} 0 R >> >> /Contents ${n + 1} 0 R >>');
    final dibujo = latin1.encode('q 595 0 0 $alto 0 0 cm /I Do Q');
    objeto('<< /Length ${dibujo.length} >>', dibujo);
    objeto('<< /Type /XObject /Subtype /Image /Width ${p.ancho} /Height ${p.alto} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${p.datos.length} >>', p.datos);
  }
  final inicio = salida.length;
  texto('xref\n0 ${posiciones.length + 1}\n0000000000 65535 f \n');
  for (final x in posiciones) {
    texto('${x.toString().padLeft(10, '0')} 00000 n \n');
  }
  texto('trailer\n<< /Size ${posiciones.length + 1} /Root 1 0 R >>\nstartxref\n$inicio\n%%EOF\n');
  return salida.takeBytes();
}

class Escaner extends StatefulWidget {
  const Escaner({super.key});
  @override
  State<Escaner> createState() => _Escaner();
}

class _Escaner extends State<Escaner> {
  final paginas = <_Pagina>[];
  ui.Image? foto; // foto que se está recortando
  List<Offset> esquinas = [];
  int elegida = 0;
  bool ocupado = false;
  final nombre = TextEditingController(text: 'documento');

  @override
  void dispose() {
    foto?.dispose();
    nombre.dispose();
    super.dispose();
  }

  Future<void> tomar(ImageSource de) async {
    try {
      if (de == ImageSource.camera && !(await sinSonido(() => Permission.camera.request())).isGranted) {
        throw 'Falta el permiso de cámara.';
      }
      final f = await sinSonido(() => ImagePicker().pickImage(source: de, maxWidth: 2200, maxHeight: 2200, imageQuality: 92));
      if (f == null) return;
      final codec = await ui.instantiateImageCodec(await f.readAsBytes());
      final imagen = (await codec.getNextFrame()).image;
      if (!mounted) return imagen.dispose();
      setState(() {
        foto = imagen;
        esquinas = const [Offset(.1, .1), Offset(.9, .1), Offset(.9, .9), Offset(.1, .9)].toList();
      });
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo abrir la foto: $e');
    }
  }

  Future<void> aceptar() async {
    final f = foto!;
    setState(() => ocupado = true);
    try {
      paginas.add(await _enderezar(f, [for (final p in esquinas) Offset(p.dx * f.width, p.dy * f.height)]));
      foto = null;
      f.dispose();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => ocupado = false);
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
        var n = nombre.text.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
        if (n.isEmpty) n = 'documento';
        final archivo = File('${Directory.systemTemp.path}/escaneado.pdf');
        await archivo.writeAsBytes(_pdf(paginas));
        await subirArchivo('POST', 'messages/${c['username']}', archivo.path, '$n.pdf', {'text': ''});
        if (mounted) aviso(context, 'Documento enviado.');
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Widget _recorte(ui.Image f) => Column(children: [
        const Padding(padding: EdgeInsets.all(8), child: Text('Arrastra cada punto a una esquina del papel')),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: AspectRatio(
                aspectRatio: f.width / f.height,
                child: LayoutBuilder(builder: (context, c) {
                  final t = Size(c.maxWidth, c.maxHeight);
                  Offset real(Offset p) => Offset(p.dx * t.width, p.dy * t.height);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (e) {
                      var mejor = 0;
                      for (var i = 1; i < 4; i++) {
                        if ((real(esquinas[i]) - e.localPosition).distance < (real(esquinas[mejor]) - e.localPosition).distance) mejor = i;
                      }
                      elegida = mejor;
                    },
                    onPanUpdate: (e) => setState(() {
                      final p = esquinas[elegida] + Offset(e.delta.dx / t.width, e.delta.dy / t.height);
                      esquinas[elegida] = Offset(p.dx.clamp(0.0, 1.0), p.dy.clamp(0.0, 1.0));
                    }),
                    child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                      RawImage(image: f, fit: BoxFit.fill),
                      CustomPaint(painter: _Marco(List.of(esquinas))),
                    ]),
                  );
                }),
              ),
            ),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          TextButton(onPressed: ocupado ? null : () => setState(() => foto = null), child: const Text('Descartar')),
          FilledButton(onPressed: ocupado ? null : aceptar, child: Text(ocupado ? 'Enderezando...' : 'Enderezar')),
        ]),
        const SizedBox(height: 12),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Escáner a PDF')),
        body: SafeArea(
          child: foto != null
              ? _recorte(foto!)
              : ListView(padding: const EdgeInsets.all(16), children: [
                  FilledButton.icon(
                      onPressed: ocupado || paginas.length >= 10 ? null : () => tomar(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera),
                      label: Text(paginas.isEmpty ? 'Fotografiar documento' : 'Añadir otra página')),
                  TextButton.icon(
                      onPressed: ocupado || paginas.length >= 10 ? null : () => tomar(ImageSource.gallery),
                      icon: const Icon(Icons.photo),
                      label: const Text('Usar una foto de la galería')),
                  if (paginas.isNotEmpty) ...[
                    Text('PDF listo: ${paginas.length} página(s)'),
                    TextField(controller: nombre, decoration: const InputDecoration(labelText: 'Nombre del documento')),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: ocupado ? null : enviar, child: const Text('Enviar')),
                    TextButton(onPressed: ocupado ? null : () => setState(paginas.clear), child: const Text('Empezar de nuevo')),
                  ],
                ]),
        ),
      );
}

class _Marco extends CustomPainter {
  final List<Offset> esquinas;
  _Marco(this.esquinas);

  @override
  void paint(Canvas canvas, Size size) {
    final p = [for (final e in esquinas) Offset(e.dx * size.width, e.dy * size.height)];
    canvas.drawPath(
        Path()..addPolygon(p, true),
        Paint()
          ..color = const Color(0xFF00E676)
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke);
    for (final x in p) {
      canvas.drawCircle(x, 14, Paint()..color = const Color(0xAA00E676));
    }
  }

  @override
  bool shouldRepaint(_Marco old) => true;
}
