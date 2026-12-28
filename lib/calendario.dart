import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';

const canalRec = MethodChannel('recordatorios');
Future<List> leerRecordatorios() async => jsonDecode(await canalRec.invokeMethod('lista') as String) as List;
String _f(DateTime d) => '${d.day}/${d.month}/${d.year} ${d.hour}:${'${d.minute}'.padLeft(2, '0')}';

class Calendario extends StatefulWidget {
  const Calendario({super.key});
  @override
  State<Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<Calendario> {
  final texto = TextEditingController();
  DateTime dia = DateUtils.dateOnly(DateTime.now());
  DateTime? desde;
  TimeOfDay hora = TimeOfDay.now();
  int cada = 0;
  bool alarma = false, compartir = false;
  List lista = [], contactos = [];
  final para = <String>{};

  @override
  void initState() {
    super.initState();
    cargar();
    api('GET', 'contacts').then((c) {
      if (mounted) setState(() => contactos = c as List);
    }).catchError((_) {});
  }

  Future<void> cargar() async {
    final l = await leerRecordatorios();
    if (mounted) setState(() => lista = l);
  }

  Future<void> guardar() async {
    final t = texto.text.trim();
    if (t.isEmpty) return aviso(context, 'Escribe la descripción.');
    if (compartir && para.isEmpty) return aviso(context, 'Elige con quién compartir.');
    final horas = <int>[];
    var d = cada == 0 ? dia : (desde ?? DateUtils.dateOnly(DateTime.now()));
    while (!d.isAfter(dia)) {
      final m = DateTime(d.year, d.month, d.day, hora.hour, hora.minute);
      if (m.isAfter(DateTime.now())) horas.add(m.millisecondsSinceEpoch);
      d = DateTime(d.year, d.month, d.day + (cada == 0 ? 1 : cada));
    }
    final fin = DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
    if (!fin.isAfter(DateTime.now())) return aviso(context, 'Elige una fecha y hora futuras.');
    if (!horas.contains(fin.millisecondsSinceEpoch)) horas.add(fin.millisecondsSinceEpoch);
    // Máximo 60 avisos: se conservan los más cercanos al día señalado
    final ult = horas.length > 60 ? horas.sublist(horas.length - 60) : horas;
    await canalRec.invokeMethod('guardar', jsonEncode({
      'id': '${DateTime.now().millisecondsSinceEpoch}', 'texto': '$t (${_f(fin)})',
      'fin': fin.millisecondsSinceEpoch, 'horas': ult, 'alarma': alarma, 'nuevo': false,
    }));
    texto.clear();
    await cargar();
    try {
      if (compartir) {
        String b(int v) => v.toRadixString(36);
        final codigo = '📅[rec ${b(DateTime.now().millisecondsSinceEpoch)},${b(fin.millisecondsSinceEpoch)},${b(ult.first)},$cada,${alarma ? 1 : 0}] $t (${_f(fin)})';
        // Se envía en un minuto; el móvil del otro lo apunta en su calendario
        final cuando = '${DateTime.now().millisecondsSinceEpoch + 60000}';
        for (final u in para) {
          await api('POST', 'programados/$u', {'text': codigo, 'cuando': cuando});
        }
      }
      if (mounted) aviso(context, 'Recordatorio guardado.');
    } catch (e) {
      if (mounted) aviso(context, 'Guardado en tu móvil, pero no se pudo compartir: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hoy = DateUtils.dateOnly(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Calendario y recordatorios')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          CalendarDatePicker(initialDate: dia, firstDate: hoy, lastDate: DateTime(hoy.year + 20), onDateChanged: (d) => setState(() => dia = d)),
          TextField(controller: texto, decoration: const InputDecoration(labelText: 'Descripción')),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text('Hora del aviso: ${hora.format(context)}'),
            onTap: () async {
              final h = await showTimePicker(context: context, initialTime: hora);
              if (h != null) setState(() => hora = h);
            },
          ),
          DropdownButton<int>(
            isExpanded: true,
            value: cada,
            items: [
              for (final n in const [0, 1, 2, 3, 5, 7, 15, 30])
                DropdownMenuItem(value: n, child: Text(n == 0 ? 'Avisar solo ese día' : n == 1 ? 'Recordar todos los días' : 'Recordar cada $n días')),
            ],
            onChanged: (n) => setState(() => cada = n!),
          ),
          if (cada > 0)
            ListTile(
              leading: const Icon(Icons.event),
              title: Text(desde == null ? 'Empezar a recordar: hoy' : 'Empezar el ${desde!.day}/${desde!.month}/${desde!.year}'),
              onTap: () async {
                final d = await showDatePicker(context: context, initialDate: hoy, firstDate: hoy, lastDate: DateTime(hoy.year + 20));
                if (d != null) setState(() => desde = d);
              },
            ),
          SwitchListTile(title: Text(alarma ? 'Con alarma' : 'Solo aviso'), value: alarma, onChanged: (v) => setState(() => alarma = v)),
          SwitchListTile(title: const Text('Compartir'), value: compartir, onChanged: (v) => setState(() => compartir = v)),
          if (compartir)
            Wrap(spacing: 8, children: [
              for (final c in contactos)
                FilterChip(
                  label: Text('${c['display_name']}'),
                  selected: para.contains(c['username']),
                  onSelected: (v) => setState(() => v ? para.add('${c['username']}') : para.remove('${c['username']}')),
                ),
            ]),
          FilledButton(onPressed: guardar, child: const Text('Guardar')),
          const Divider(),
          for (final r in lista)
            ListTile(
              leading: Icon(r['nuevo'] == true ? Icons.notifications_active : Icons.event_note),
              title: Text('${r['texto']}'),
              onTap: () async {
                await canalRec.invokeMethod('visto', r['id']);
                await cargar();
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await canalRec.invokeMethod('borrar', r['id']);
                  await cargar();
                },
              ),
            ),
        ]),
      ),
    );
  }
}

// Icono de la ventana de contactos con los recordatorios sin ver
class IconoRecordatorios extends StatelessWidget {
  final double k;
  const IconoRecordatorios(this.k, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: Stream.periodic(const Duration(seconds: 2), (i) => i).asyncMap((_) async => (await leerRecordatorios()).where((r) => r['nuevo'] == true).length),
        initialData: 0,
        builder: (context, s) => InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Calendario())),
          child: Row(children: [
            Icon(Icons.calendar_month, size: 48 * k, color: const Color(0xFF2B6CB0)),
            SizedBox(width: 8 * k),
            Text('(${s.data})', style: TextStyle(fontSize: 28 * k, color: const Color(0xFF0B2A47), fontWeight: (s.data ?? 0) > 0 ? FontWeight.bold : FontWeight.normal)),
          ]),
        ),
      );
}
