// Fondo vivo: el chat cambia según la hora y el clima de la otra persona.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'divertido.dart' show p;
import 'main.dart';

class FondoVivo extends StatefulWidget {
  final String de;
  final Widget child;
  const FondoVivo({super.key, required this.de, required this.child});
  @override
  State<FondoVivo> createState() => _FondoVivo();
}

class _FondoVivo extends State<FondoVivo> {
  String? rotulo;
  List<Color> colores = const [];

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    if (!(p.getBool('fondo_vivo') ?? false)) return;
    try {
      final l = await api('GET', 'lugar/${widget.de}');
      if (l['lat'] == null) return;
      final r = await http
          .get(Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=${l['lat']}&longitude=${l['lon']}&current=weather_code,is_day,temperature_2m&timezone=auto'))
          .timeout(const Duration(seconds: 10));
      final j = jsonDecode(r.body) as Map;
      final ahora = j['current'] as Map;
      final dia = ahora['is_day'] == 1;
      final clima = (ahora['weather_code'] as num).toInt();
      final hora = DateTime.now().toUtc().add(Duration(seconds: (j['utc_offset_seconds'] as num).toInt()));
      final icono = clima >= 95
          ? '⛈️'
          : (clima >= 71 && clima <= 77) || clima == 85 || clima == 86
              ? '❄️'
              : clima >= 51
                  ? '🌧️'
                  : clima >= 2
                      ? '☁️'
                      : dia
                          ? '☀️'
                          : '🌙';
      if (!mounted) return;
      setState(() {
        rotulo = '$icono ${l['nombre']} · ${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')} · ${(ahora['temperature_2m'] as num).round()} °C';
        colores = !dia
            ? const [Color(0xFF9FA8DA), Color(0xFFE8EAF6)]
            : clima >= 51
                ? const [Color(0xFFB0BEC5), Color(0xFFECEFF1)]
                : const [Color(0xFF81D4FA), Color(0xFFFFF8E1)];
      });
    } catch (_) {} // sin datos se queda el fondo de siempre
  }

  @override
  Widget build(BuildContext context) {
    final r = rotulo;
    if (r == null) return widget.child;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colores)),
      child: Column(children: [
        Text(r, style: const TextStyle(fontSize: 12, color: Colors.black87)),
        Expanded(child: widget.child),
      ]),
    );
  }
}

class AjustesFondo extends StatefulWidget {
  const AjustesFondo({super.key});
  @override
  State<AjustesFondo> createState() => _AjustesFondo();
}

class _AjustesFondo extends State<AjustesFondo> {
  final ciudad = TextEditingController();
  String estado = '';

  @override
  void initState() {
    super.initState();
    api('GET', 'lugar/$yo').then((l) {
      if (mounted) setState(() => estado = l['nombre'] == null ? 'No compartes tu ciudad.' : 'Compartes: ${l['nombre']}');
    }).catchError((_) {});
  }

  Future<void> guardar() async {
    try {
      final r = await http.get(Uri.parse('https://geocoding-api.open-meteo.com/v1/search?count=1&language=es&name=${Uri.encodeQueryComponent(ciudad.text.trim())}'));
      final l = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['results'] as List?;
      if (l == null || l.isEmpty) throw 'No encuentro esa ciudad.';
      final c = l.first as Map;
      final nombre = '${c['name']}, ${c['country']}';
      await api('POST', 'lugar', {'nombre': nombre, 'lat': c['latitude'], 'lon': c['longitude']});
      if (mounted) setState(() => estado = 'Compartes: $nombre');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Fondo vivo')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            SwitchListTile(
              title: const Text('Ver el fondo vivo en mis chats'),
              value: p.getBool('fondo_vivo') ?? false,
              onChanged: (v) async {
                await p.setBool('fondo_vivo', v);
                if (mounted) setState(() {});
              },
            ),
            TextField(controller: ciudad, decoration: const InputDecoration(labelText: 'Mi ciudad')),
            FilledButton(onPressed: guardar, child: const Text('Compartir mi ciudad')),
            TextButton(
              onPressed: () async {
                try {
                  await api('POST', 'lugar', {'nombre': ''});
                  if (mounted) setState(() => estado = 'No compartes tu ciudad.');
                } catch (e) {
                  if (mounted) aviso(context, e);
                }
              },
              child: const Text('Dejar de compartir'),
            ),
            Text(estado),
          ]),
        ),
      );
}
