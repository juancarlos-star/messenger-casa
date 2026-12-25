// Voces divertidas y palabras con animación (todo en el móvil, sin servidor).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias, cargadas en main() antes de arrancar la app.
late SharedPreferences p;

const voces = {'normal': 'Normal', 'ardilla': '🐿️ Ardilla', 'gigante': '🗿 Gigante', 'robot': '🤖 Robot'};
String get vozElegida => p.getString('voz') ?? 'normal';

/// Transforma un WAV PCM de 16 bits mono. Ardilla y gigante cambian la velocidad de
/// reproducción; robot multiplica la señal por una onda.
Future<void> cambiarVoz(String ruta, String voz) async {
  final b = await File(ruta).readAsBytes();
  final d = ByteData.sublistView(b);
  var i = 12, fmt = 0, datos = 0, largo = 0;
  while (i + 8 <= b.length) {
    final id = String.fromCharCodes(b, i, i + 4);
    final n = d.getUint32(i + 4, Endian.little);
    if (id == 'fmt ') fmt = i + 8;
    if (id == 'data') {
      datos = i + 8;
      largo = math.min(n, b.length - datos);
      break;
    }
    i += 8 + n + (n & 1);
  }
  if (fmt == 0 || datos == 0) return;
  final hz = d.getUint32(fmt + 4, Endian.little);
  if (voz == 'robot') {
    for (var k = 0; k + 1 < largo; k += 2) {
      final s = d.getInt16(datos + k, Endian.little);
      final onda = math.sin(2 * math.pi * 60 * (k / 2) / hz);
      d.setInt16(datos + k, (s * (0.15 + 0.85 * onda) ).round().clamp(-32768, 32767), Endian.little);
    }
  } else {
    final nuevo = (hz * (voz == 'ardilla' ? 1.5 : 0.72)).round();
    d.setUint32(fmt + 4, nuevo, Endian.little);
    d.setUint32(fmt + 8, nuevo * 2, Endian.little);
  }
  await File(ruta).writeAsBytes(b, flush: true);
}

const _palabras = {
  'pizza': '🍕',
  'felicidades': '🎆',
  'cumpleaños': '🎂',
  'te quiero': '❤️',
  'fútbol': '⚽',
  'gol': '⚽',
  'navidad': '🎄',
  'helado': '🍦',
  'buenas noches': '🌙',
};

/// Lluvia de dibujos si el texto contiene alguna de las palabras.
void animarTexto(BuildContext context, String texto) {
  if (!(p.getBool('lluvia') ?? true)) return;
  final t = texto.toLowerCase();
  for (final e in _palabras.entries) {
    if (!RegExp('(^|[^a-záéíóúñ])${e.key}(\$|[^a-záéíóúñ])').hasMatch(t)) continue;
    late OverlayEntry capa;
    capa = OverlayEntry(builder: (_) => _Lluvia(e.value, () => capa.remove()));
    Overlay.of(context).insert(capa);
    return;
  }
}

class _Lluvia extends StatefulWidget {
  final String dibujo;
  final VoidCallback fin;
  const _Lluvia(this.dibujo, this.fin);
  @override
  State<_Lluvia> createState() => _EstadoLluvia();
}

class _EstadoLluvia extends State<_Lluvia> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 3));
  final gotas = List.generate(30, (_) => (math.Random().nextDouble(), math.Random().nextDouble(), 24 + math.Random().nextDouble() * 24));

  @override
  void initState() {
    super.initState();
    c.forward().whenComplete(widget.fin);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: c,
        builder: (_, __) => Stack(children: [
          for (final g in gotas)
            Positioned(
              left: g.$1 * (s.width - 40),
              top: -60 - g.$2 * s.height * .6 + c.value * s.height * 1.7,
              child: Text(widget.dibujo, style: TextStyle(fontSize: g.$3, decoration: TextDecoration.none)),
            ),
        ]),
      ),
    );
  }
}

class VocesDivertidas extends StatefulWidget {
  const VocesDivertidas({super.key});
  @override
  State<VocesDivertidas> createState() => _Voces();
}

class _Voces extends State<VocesDivertidas> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Voces divertidas')),
        body: SafeArea(
          child: ListView(children: [
            const ListTile(title: Text('Elige la voz. Se usará en tus próximas notas de voz hasta que la cambies.')),
            for (final v in voces.entries)
              ListTile(
                title: Text(v.value),
                trailing: vozElegida == v.key ? const Icon(Icons.check, color: Colors.green) : null,
                onTap: () async {
                  await p.setString('voz', v.key);
                  if (mounted) setState(() {});
                },
              ),
          ]),
        ),
      );
}

class Palabras extends StatefulWidget {
  const Palabras({super.key});
  @override
  State<Palabras> createState() => _EstadoPalabras();
}

class _EstadoPalabras extends State<Palabras> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Palabras con animación')),
        body: SafeArea(
          child: ListView(children: [
            SwitchListTile(
              title: const Text('Mostrar animaciones'),
              value: p.getBool('lluvia') ?? true,
              onChanged: (v) async {
                await p.setBool('lluvia', v);
                if (mounted) setState(() {});
              },
            ),
            for (final e in _palabras.entries) ListTile(leading: Text(e.value, style: const TextStyle(fontSize: 24)), title: Text(e.key)),
          ]),
        ),
      );
}
