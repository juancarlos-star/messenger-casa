// Fábrica de guiños: dibujas (se repite como lo trazaste), grabas un sonido y lo envías.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'main.dart';

const _colores = [Color(0xFFE53935), Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFFFDD835), Color(0xFF000000)];

/// Cada trazo es [color, x, y, ms, x, y, ms, ...] con x e y entre 0 y 1.
class _Pintor extends CustomPainter {
  final List trazos;
  final num hasta;
  _Pintor(this.trazos, this.hasta);
  @override
  void paint(Canvas c, Size s) {
    for (final t in trazos) {
      final pincel = Paint()
        ..color = _colores[(t[0] as num).toInt()]
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round;
      Offset? antes;
      for (var i = 1; i + 2 < t.length; i += 3) {
        if ((t[i + 2] as num) > hasta) break;
        final punto = Offset((t[i] as num) * s.width, (t[i + 1] as num) * s.height);
        c.drawLine(antes ?? punto, punto, pincel);
        antes = punto;
      }
    }
  }

  @override
  bool shouldRepaint(_Pintor v) => true;
}

/// Reproduce un guiño recibido sobre la pantalla.
Future<void> verGuinoPropio(BuildContext context, Map archivo) async {
  try {
    final j = jsonDecode(await File(await bajar(archivo)).readAsString()) as Map;
    File? sonido;
    if (j['audio'] != null) {
      sonido = File('${Directory.systemTemp.path}/guino_${DateTime.now().millisecondsSinceEpoch}.m4a');
      await sonido.writeAsBytes(base64Decode(j['audio'] as String));
    }
    if (!context.mounted) return;
    late OverlayEntry capa;
    capa = OverlayEntry(builder: (_) => _Animacion(j['trazos'] as List, sonido?.path, () => capa.remove()));
    Overlay.of(context).insert(capa);
  } catch (e) {
    if (context.mounted) aviso(context, 'No se pudo ver el guiño.');
  }
}

class _Animacion extends StatefulWidget {
  final List trazos;
  final String? sonido;
  final VoidCallback fin;
  const _Animacion(this.trazos, this.sonido, this.fin);
  @override
  State<_Animacion> createState() => _EstadoAnimacion();
}

class _EstadoAnimacion extends State<_Animacion> {
  final jugador = AudioPlayer();
  final reloj = Stopwatch()..start();
  late final Timer tic;
  late final num total;

  @override
  void initState() {
    super.initState();
    total = widget.trazos.fold<num>(0, (m, t) => t.length > 3 && (t.last as num) > m ? t.last as num : m);
    if (widget.sonido != null) jugador.play(DeviceFileSource(widget.sonido!));
    tic = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (reloj.elapsedMilliseconds > total + 2500) {
        widget.fin();
      } else if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    tic.cancel();
    jugador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.fin,
        child: Container(
          color: Colors.white70,
          alignment: Alignment.center,
          child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _Pintor(widget.trazos, reloj.elapsedMilliseconds), size: Size.infinite)),
        ),
      );
}

class Fabrica extends StatefulWidget {
  const Fabrica({super.key});
  @override
  State<Fabrica> createState() => _Fabrica();
}

class _Fabrica extends State<Fabrica> {
  final List<List<num>> trazos = [];
  final reloj = Stopwatch();
  final grabador = AudioRecorder();
  int color = 0;
  String? sonido;
  bool grabando = false, enviando = false;

  @override
  void dispose() {
    grabador.dispose();
    super.dispose();
  }

  void punto(Offset o, double lado) {
    setState(() => trazos.last.addAll([(o.dx / lado).clamp(0, 1), (o.dy / lado).clamp(0, 1), reloj.elapsedMilliseconds]));
  }

  Future<void> grabar() async {
    try {
      if (grabando) {
        final r = await grabador.stop();
        if (mounted) setState(() {
          grabando = false;
          sonido = r;
        });
        return;
      }
      if (!await sinSonido(() => grabador.hasPermission())) throw 'Falta el permiso del micrófono.';
      await grabador.start(const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
          path: '${Directory.systemTemp.path}/fabrica_${DateTime.now().millisecondsSinceEpoch}.m4a');
      if (mounted) setState(() => grabando = true);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> enviar() async {
    if (trazos.isEmpty) return aviso(context, 'Primero dibuja algo.');
    setState(() => enviando = true);
    try {
      if (grabando) await grabar();
      final s = sonido;
      final archivo = File('${Directory.systemTemp.path}/mio_${DateTime.now().millisecondsSinceEpoch}.guino');
      await archivo.writeAsString(jsonEncode({'trazos': trazos, 'audio': s == null ? null : base64Encode(await File(s).readAsBytes())}));
      final cs = await api('GET', 'contacts') as List;
      if (!mounted) return;
      final c = await showDialog<String>(
        context: context,
        builder: (d) => SimpleDialog(title: const Text('Enviar a...'), children: [
          for (final x in cs) SimpleDialogOption(onPressed: () => Navigator.pop(d, '${x['username']}'), child: Text('${x['display_name']}')),
        ]),
      );
      if (c != null) {
        await subirArchivo('POST', 'messages/$c', archivo.path, 'mi.guino', {'text': ''});
        if (mounted) aviso(context, 'Guiño enviado.');
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Fábrica de guiños')),
        body: SafeArea(
          child: Column(children: [
            LayoutBuilder(builder: (_, m) {
              final lado = m.maxWidth;
              return GestureDetector(
                onPanStart: (d) {
                  if (trazos.isEmpty) {
                    reloj
                      ..reset()
                      ..start();
                  }
                  trazos.add([color]);
                  punto(d.localPosition, lado);
                },
                onPanUpdate: (d) => punto(d.localPosition, lado),
                child: Container(width: lado, height: lado, color: const Color(0xFFF2F2F2), child: CustomPaint(painter: _Pintor(trazos, double.infinity))),
              );
            }),
            Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
              for (var i = 0; i < _colores.length; i++)
                IconButton(icon: Icon(color == i ? Icons.radio_button_checked : Icons.circle, color: _colores[i]), onPressed: () => setState(() => color = i)),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(trazos.clear)),
            ]),
            TextButton.icon(
              onPressed: grabar,
              icon: Icon(grabando ? Icons.stop : Icons.mic),
              label: Text(grabando ? 'Parar' : sonido == null ? 'Grabar sonido' : 'Grabar otra vez'),
            ),
            FilledButton(onPressed: enviando ? null : enviar, child: const Text('Enviar guiño')),
          ]),
        ),
      );
}
