import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';

// ---------- Agregar contactos con códigos de un solo uso ----------
class Invitaciones extends StatefulWidget {
  const Invitaciones({super.key});
  @override
  State<Invitaciones> createState() => _Invitaciones();
}

class _Invitaciones extends State<Invitaciones> {
  final entrada = TextEditingController();
  List lista = [];
  String codigo = '';
  bool familia = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> intentar(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) aviso(context, e);
    }
  }

  Future<void> cargar() => intentar(() async {
        final l = await api('GET', 'mis-contactos') as List;
        if (mounted) setState(() => lista = l);
      });

  Future<void> crear() => intentar(() async {
        final r = await api('POST', 'invitaciones', {'familia': familia});
        if (mounted) setState(() => codigo = '${r['codigo']}');
      });

  Future<void> usar() => intentar(() async {
        final r = await api('POST', 'invitaciones/usar', {'codigo': entrada.text});
        entrada.clear();
        if (mounted) aviso(context, 'Ya tienes a ${r['nombre']} en tus contactos.');
        await cargar();
      });

  Future<void> quitar(Map c) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Quitar a ${c['display_name']}?'),
        content: const Text('Dejaréis de veros en contactos. Los mensajes no se borran.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (si != true) return;
    await intentar(() async {
      await api('DELETE', 'mis-contactos/${c['username']}');
      await cargar();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Agregar contactos')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Invitar a alguien', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(soyDueno
                ? 'El código sirve una sola vez y caduca en 7 días. Vale para registrarse o para una cuenta que ya existe.'
                : 'El código sirve una sola vez y caduca en 7 días. Vale para alguien que ya tiene cuenta.'),
            if (soyDueno)
              SwitchListTile(
                title: const Text('Es de la familia'),
                subtitle: const Text('Verá el álbum, la compra y el calendario'),
                value: familia,
                onChanged: (v) => setState(() {
                  familia = v;
                  codigo = '';
                }),
              ),
            FilledButton(onPressed: crear, child: const Text('Crear código')),
            if (codigo.isNotEmpty)
              ListTile(
                title: SelectableText(codigo, style: const TextStyle(fontSize: 26, letterSpacing: 3)),
                trailing: IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: codigo));
                    aviso(context, 'Código copiado.');
                  },
                ),
              ),
            const Divider(height: 32),
            const Text('Tengo un código', style: TextStyle(fontWeight: FontWeight.bold)),
            TextField(controller: entrada, autocorrect: false, textCapitalization: TextCapitalization.characters),
            const SizedBox(height: 8),
            FilledButton(onPressed: usar, child: const Text('Añadir contacto')),
            const Divider(height: 32),
            const Text('Mis contactos', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final c in lista)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${c['display_name']}'),
                subtitle: Text(soyDueno && c['familia'] == 1 ? '${c['username']} · familia' : '${c['username']}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (soyDueno)
                    IconButton(
                      tooltip: 'Familia',
                      icon: Icon(c['familia'] == 1 ? Icons.home : Icons.home_outlined),
                      onPressed: () => intentar(() async {
                        await api('PUT', 'mis-contactos/${c['username']}/familia', {'familia': c['familia'] != 1});
                        await cargar();
                      }),
                    ),
                  IconButton(tooltip: 'Quitar', icon: const Icon(Icons.person_remove), onPressed: () => quitar(c as Map)),
                ]),
              ),
          ]),
        ),
      );
}
