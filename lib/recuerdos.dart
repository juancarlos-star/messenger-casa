// Cuenta atrás (usa el calendario familiar) y Tal día como hoy (usa el historial del chat).
import 'package:flutter/material.dart';
import 'main.dart';

class CuentaAtras extends StatefulWidget {
  const CuentaAtras({super.key});
  @override
  State<CuentaAtras> createState() => _CuentaAtras();
}

class _CuentaAtras extends State<CuentaAtras> {
  List citas = [];
  bool cargando = true;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'casa');
      citas = r['agenda'] as List;
    } catch (e) {
      if (mounted) aviso(context, e);
    }
    if (mounted) setState(() => cargando = false);
  }

  Future<void> nueva() async {
    var titulo = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Qué esperamos?'),
        content: TextField(autofocus: true, onChanged: (v) => titulo = v, decoration: const InputDecoration(hintText: 'Cumpleaños, viaje, vernos...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Elegir día')),
        ],
      ),
    );
    if (ok != true || titulo.trim().isEmpty || !mounted) return;
    final hoy = DateTime.now();
    final dia = await showDatePicker(context: context, initialDate: hoy.add(const Duration(days: 1)), firstDate: hoy.add(const Duration(days: 1)), lastDate: DateTime(hoy.year + 3));
    if (dia == null) return;
    try {
      await api('POST', 'casa/agenda', {'titulo': titulo.trim(), 'cuando': DateTime(dia.year, dia.month, dia.day, 12).millisecondsSinceEpoch});
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  // Días de calendario (en UTC para que el cambio de hora no reste uno)
  int faltan(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms), h = DateTime.now();
    return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(h.year, h.month, h.day)).inDays;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cuenta atrás')),
        floatingActionButton: FloatingActionButton(onPressed: nueva, child: const Icon(Icons.add)),
        body: cargando
            ? const Center(child: CircularProgressIndicator())
            : citas.isEmpty
                ? const Center(child: Text('Pulsa + para añadir una fecha'))
                : ListView(children: [
                    for (final c in citas)
                      if (faltan(c['cuando']) >= 0)
                        Card(
                          child: ListTile(
                            leading: Text('${faltan(c['cuando'])}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Color(0xFF1565C0))),
                            title: Text('${c['titulo']}'),
                            subtitle: Text(faltan(c['cuando']) == 0 ? '¡Es hoy!' : faltan(c['cuando']) == 1 ? 'día: es mañana' : 'días'),
                          ),
                        ),
                  ]),
      );
}

class TalDia extends StatefulWidget {
  const TalDia({super.key});
  @override
  State<TalDia> createState() => _TalDia();
}

class _TalDia extends State<TalDia> {
  final recuerdos = <Map>[];
  bool cargando = true, fallo = false;

  @override
  void initState() {
    super.initState();
    buscar();
  }

  // Mismo día del mes, en meses o años anteriores
  bool esRecuerdo(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms), h = DateTime.now();
    return d.day == h.day && (d.year < h.year || d.month < h.month);
  }

  Future<void> buscar() async {
    try {
      for (final c in await api('GET', 'contacts') as List) {
        int? antes;
        while (mounted) {
          final r = await api('GET', 'messages/${c['username']}?limit=200${antes == null ? '' : '&before=$antes'}') as List;
          for (final m in r) {
            if (m['file'] != null && ['image', 'video', 'audio'].contains(m['type']) && m['expires_at'] == null && esRecuerdo(m['created_at'])) {
              recuerdos.add({...m as Map, 'con': c['display_name']});
            }
          }
          if (r.length < 200) break;
          antes = r.first['id'] as int;
        }
      }
    } catch (_) {
      fallo = true;
    }
    recuerdos.sort((a, b) => (b['created_at'] as int).compareTo(a['created_at'] as int));
    if (mounted) setState(() => cargando = false);
  }

  Widget fila(Map m) {
    final d = DateTime.fromMillisecondsSinceEpoch(m['created_at']);
    final texto = '${m['con']} · ${d.day}/${d.month}/${d.year}';
    final f = m['file'] as Map;
    if (m['type'] == 'audio') {
      return Card(child: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(texto), NotaVoz(f, fecha: m['created_at'] as int)])));
    }
    final video = m['type'] == 'video';
    return Card(
      child: ListTile(
        leading: Icon(video ? Icons.play_circle : Icons.photo, size: 36),
        title: Text(video ? 'Video' : 'Foto'),
        subtitle: Text(texto),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => video ? VisorVideo(f) : Visor(f))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tal día como hoy')),
        body: cargando
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: ListView(padding: const EdgeInsets.all(8), children: [
                  if (fallo) const Text('No se pudo revisar todo. Comprueba la conexión y vuelve a entrar.'),
                  if (recuerdos.isEmpty && !fallo) const Text('Todavía no hay fotos, videos ni audios de un día como hoy.'),
                  for (final m in recuerdos) fila(m),
                ]),
              ),
      );
}
