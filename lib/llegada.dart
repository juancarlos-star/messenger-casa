// "Ya llegué": reutiliza el servicio de ubicación (funciona con la app cerrada).
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'main.dart';

class YaLlegue extends StatefulWidget {
  const YaLlegue({super.key});
  @override
  State<YaLlegue> createState() => _YaLlegue();
}

class _YaLlegue extends State<YaLlegue> {
  List guardados = [];

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'lugares') as List;
      if (mounted) setState(() => guardados = r);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> empezar(String tipo, String nombre, int minutos, [String? para]) async {
    try {
      if (!(await Permission.locationWhenInUse.request()).isGranted) throw 'Falta el permiso de ubicación.';
      if (!await Permission.location.serviceStatus.isEnabled) throw 'Activa la ubicación del móvil.';
      await api('POST', 'llegada', {'tipo': tipo, 'nombre': nombre, 'para': para});
      final ok = await nativo.invokeMethod('ubicacion_iniciar', {'url': 'https://$host/api/llegada', 'token': token, 'minutos': minutos});
      if (ok != true) throw 'Android no permitió usar la ubicación.';
      if (mounted) {
        aviso(context, tipo == 'guardar' ? 'Quédate aquí un minuto y toca el botón de actualizar.' : 'Avisaré al llegar a $nombre.');
      }
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> ir(String nombre) async {
    try {
      final contactos = await api('GET', 'contacts') as List;
      if (!mounted) return;
      final para = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(title: const Text('¿A quién aviso?'), children: [
          for (final u in contactos)
            SimpleDialogOption(onPressed: () => Navigator.pop(c, '${u['username']}'), child: Text('${u['display_name']}')),
        ]),
      );
      if (para != null) await empezar('ir', nombre, 180, para);
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> cancelar() async {
    try {
      await nativo.invokeMethod('ubicacion_parar');
      await api('DELETE', 'llegada');
      if (mounted) aviso(context, 'Aviso cancelado.');
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ya llegué'), actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: cargar)]),
        body: SafeArea(
          child: ListView(children: [
            for (final n in ['Casa', 'Colegio', 'Trabajo'])
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    Wrap(spacing: 8, children: [
                      OutlinedButton(onPressed: () => empezar('guardar', n, 2), child: const Text('Guardar donde estoy')),
                      if (guardados.contains(n)) FilledButton(onPressed: () => ir(n), child: const Text('Voy hacia aquí')),
                    ]),
                  ]),
                ),
              ),
            TextButton(onPressed: cancelar, child: const Text('Cancelar el aviso en marcha')),
          ]),
        ),
      );
}
