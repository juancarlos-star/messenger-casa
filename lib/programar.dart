// Mensajes programados y Cápsula del tiempo (se guardan en el NAS).
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'main.dart';

class Programar extends StatefulWidget {
  final bool capsula, recordatorio;
  const Programar({super.key, this.capsula = false, this.recordatorio = false});
  @override
  State<Programar> createState() => _Programar();
}

class _Programar extends State<Programar> {
  List contactos = [], pendientes = [];
  String? destino, archivo;
  DateTime? cuando;
  bool enviando = false;
  final texto = TextEditingController();

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final c = await api('GET', 'contacts') as List;
      final l = await api('GET', 'programados') as List;
      if (mounted) setState(() {
        contactos = c;
        pendientes = l;
      });
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  String fecha(DateTime d) {
    String n(int v) => v.toString().padLeft(2, '0');
    return '${n(d.day)}/${n(d.month)}/${d.year} ${n(d.hour)}:${n(d.minute)}';
  }

  Future<void> elegirFecha() async {
    final hoy = DateTime.now();
    final dia = await showDatePicker(context: context, initialDate: hoy, firstDate: hoy, lastDate: DateTime(hoy.year + 20));
    if (dia == null || !mounted) return;
    final h = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (h != null && mounted) setState(() => cuando = DateTime(dia.year, dia.month, dia.day, h.hour, h.minute));
  }

  Future<void> adjuntar(bool video) async {
    final x = await sinSonido(() => video
        ? ImagePicker().pickVideo(source: ImageSource.gallery)
        : ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600));
    if (x != null && mounted) setState(() => archivo = x.path);
  }

  Future<void> guardar() async {
    final d = cuando, para = destino;
    if (para == null || d == null || (texto.text.trim().isEmpty && archivo == null)) {
      return aviso(context, 'Elige contacto, fecha y escribe algo o adjunta un archivo.');
    }
    if (!d.isAfter(DateTime.now())) return aviso(context, 'Elige una hora futura.');
    setState(() => enviando = true);
    try {
      final t = widget.capsula
          ? '🕰️ Cápsula del tiempo\n${texto.text.trim()}'
          : widget.recordatorio
              ? '⏰ Recordatorio: ${texto.text.trim()}'
              : texto.text.trim();
      final datos = {'text': t, 'cuando': '${d.millisecondsSinceEpoch}'};
      final a = archivo;
      if (a == null) {
        await api('POST', 'programados/$para', datos);
      } else {
        await subirArchivo('POST', 'programados/$para', a, a.split('/').last, datos);
      }
      texto.clear();
      archivo = null;
      cuando = null;
      if (mounted) aviso(context, 'Guardado en el NAS.');
      await cargar();
    } catch (e) {
      if (mounted) aviso(context, e);
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.capsula ? 'Cápsula del tiempo' : widget.recordatorio ? 'Recordatorios para el otro' : 'Mensajes programados')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Wrap(spacing: 8, children: [
              for (final c in contactos)
                ChoiceChip(
                  label: Text('${c['display_name']}'),
                  selected: destino == c['username'],
                  onSelected: (_) => setState(() => destino = '${c['username']}'),
                ),
            ]),
            TextField(controller: texto, maxLines: 3, decoration: const InputDecoration(labelText: 'Mensaje')),
            if (!widget.recordatorio) Wrap(spacing: 8, children: [
              TextButton.icon(onPressed: () => adjuntar(false), icon: const Icon(Icons.photo), label: const Text('Foto')),
              TextButton.icon(onPressed: () => adjuntar(true), icon: const Icon(Icons.videocam), label: const Text('Vídeo')),
              if (archivo != null) InputChip(label: const Text('Archivo adjunto'), onDeleted: () => setState(() => archivo = null)),
            ]),
            OutlinedButton(onPressed: elegirFecha, child: Text(cuando == null ? 'Elegir día y hora' : fecha(cuando!))),
            if (widget.capsula)
              Wrap(spacing: 8, children: [
                for (final anos in const [1, 5])
                  TextButton(
                    onPressed: () {
                      final h = DateTime.now();
                      setState(() => cuando = DateTime(h.year + anos, h.month, h.day, h.hour, h.minute));
                    },
                    child: Text(anos == 1 ? 'Dentro de 1 año' : 'Dentro de $anos años'),
                  ),
              ]),
            FilledButton(onPressed: enviando ? null : guardar, child: Text(widget.capsula ? 'Cerrar la cápsula' : widget.recordatorio ? 'Crear recordatorio' : 'Programar')),
            const Divider(),
            const Text('Pendientes de enviar'),
            for (final m in pendientes)
              ListTile(
                title: Text('${m['text']}'.isEmpty ? '${m['file_name']}' : '${m['text']}'),
                subtitle: Text('${m['to_user']} · ${fecha(DateTime.fromMillisecondsSinceEpoch(m['cuando'] as int))}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    try {
                      await api('DELETE', 'programados/${m['id']}');
                      await cargar();
                    } catch (e) {
                      if (mounted) aviso(context, e);
                    }
                  },
                ),
              ),
          ]),
        ),
      );
}
