// Buscar dentro de las notas de voz.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class BuscarAudios extends StatefulWidget {
  const BuscarAudios({super.key});
  @override
  State<BuscarAudios> createState() => _BuscarAudios();
}

class _BuscarAudios extends State<BuscarAudios> {
  final texto = TextEditingController();
  final jugador = AudioPlayer();
  List resultados = [];
  String estado = 'Escribe una palabra y pulsa la lupa.';

  @override
  void dispose() {
    jugador.dispose();
    super.dispose();
  }

  Future<void> buscar() async {
    final q = texto.text.trim();
    if (q.isEmpty) return;
    setState(() => estado = 'Buscando...');
    try {
      final r = await api('GET', 'buscar-audios?q=${Uri.encodeQueryComponent(q)}');
      if (!mounted) return;
      setState(() {
        resultados = r['resultados'] as List;
        final faltan = r['pendientes'] as int;
        estado = '${resultados.length} encontrado(s).'
            '${faltan > 0 ? '\nQuedan $faltan audios por transcribir. Espera un minuto y vuelve a buscar.' : ''}';
      });
    } catch (e) {
      if (mounted) setState(() => estado = '$e');
    }
  }

  Future<void> oir(Map m) async {
    try {
      final ruta = await bajar(m['file'] as Map);
      await jugador.stop();
      await jugador.play(DeviceFileSource(ruta));
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  String fecha(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String n(int v) => v.toString().padLeft(2, '0');
    return '${n(d.day)}/${n(d.month)}/${d.year} ${n(d.hour)}:${n(d.minute)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Buscar en audios')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              controller: texto,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => buscar(),
              decoration: InputDecoration(labelText: 'Palabra, por ejemplo cumpleaños', suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: buscar)),
            ),
            Padding(padding: const EdgeInsets.all(8), child: Text(estado)),
            for (final m in resultados)
              ListTile(
                leading: const Icon(Icons.play_circle, color: Colors.blue, size: 36),
                title: Text('${m['transcript']}', maxLines: 3, overflow: TextOverflow.ellipsis),
                subtitle: Text('${m['from'] == yo ? 'Tú' : m['from']} · ${fecha(m['created_at'] as int)}'),
                onTap: () => oir(m as Map),
              ),
          ]),
        ),
      );
}
