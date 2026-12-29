// Batería del otro y estado del NAS.
import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';

Timer? _relojBateria;

Future<void> enviarBateria() async {
  if (token.isEmpty) return;
  try {
    final info = await nativo.invokeMapMethod<String, dynamic>('ajuste', 'info');
    final n = info?['carga'];
    if (n is int) await api('POST', 'bateria', {'nivel': n});
  } catch (_) {} // sin conexión: se envía en la siguiente vuelta
}

void iniciarBateria() {
  _relojBateria?.cancel();
  _relojBateria = Timer.periodic(const Duration(minutes: 5), (_) => enviarBateria());
  enviarBateria();
}

/// Pantalla sencilla que pide una lista al servidor y se actualiza deslizando.
class _Lista extends StatefulWidget {
  final String titulo, ruta;
  final List<Widget> Function(dynamic datos) filas;
  const _Lista(this.titulo, this.ruta, this.filas);
  @override
  State<_Lista> createState() => _ListaEstado();
}

class _ListaEstado extends State<_Lista> {
  dynamic datos;
  String? error;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      await enviarBateria();
      final r = await api('GET', widget.ruta);
      datos = r;
      error = null;
    } catch (e) {
      error = 'No se pudo conectar con el NAS. Desliza hacia abajo para reintentar.';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.titulo)),
        body: RefreshIndicator(
          onRefresh: cargar,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
            if (error != null) Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
            if (datos != null && error == null) ...widget.filas(datos),
            if (datos == null && error == null) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          ]),
        ),
      );
}

String _hace(int ms) {
  final m = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms)).inMinutes;
  if (m < 2) return 'ahora';
  if (m < 60) return 'hace $m min';
  if (m < 1440) return 'hace ${m ~/ 60} h';
  return 'hace ${m ~/ 1440} días';
}

class Bateria extends StatelessWidget {
  const Bateria({super.key});
  @override
  Widget build(BuildContext context) => _Lista('Batería de la familia', 'bateria', (d) => [
        if ((d as List).isEmpty) const ListTile(title: Text('Nadie ha enviado su batería todavía')),
        for (final u in d)
          ListTile(
            leading: Icon(u['nivel'] <= 20 ? Icons.battery_alert : Icons.battery_std, color: u['nivel'] <= 20 ? Colors.red : Colors.green),
            title: Text('${u['nombre']}: ${u['nivel']} %'),
            subtitle: Text('Dato de ${_hace(u['at'])}'),
          ),
      ]);
}

class EstadoNas extends StatelessWidget {
  const EstadoNas({super.key});
  @override
  Widget build(BuildContext context) => _Lista('Estado del NAS', 'nas', (d) => [
        const ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('NAS encendido')),
        ListTile(leading: const Icon(Icons.storage), title: Text('Libres ${d['libre']} GB de ${d['total']} GB')),
        ListTile(leading: const Icon(Icons.backup), title: Text(d['copia'] == null ? 'Sin copias registradas por la app' : 'Última copia: ${_hace(d['copia'])}')),
      ]);
}
