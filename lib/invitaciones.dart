import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'google.dart';
import 'main.dart';

// ---------- Amigos: añadir por Gmail, solicitudes e invitaciones ----------
class Invitaciones extends StatefulWidget {
  const Invitaciones({super.key});
  @override
  State<Invitaciones> createState() => _Invitaciones();
}

class _Invitaciones extends State<Invitaciones> {
  final correo = TextEditingController();
  List amigos = [], solicitudes = [], invitados = [];
  String miCorreo = '';
  bool familia = false, cargado = false;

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
        final r = await api('GET', 'amigos');
        final l = await api('GET', 'mis-contactos') as List;
        if (!mounted) return;
        setState(() {
          miCorreo = '${r['email']}';
          solicitudes = r['solicitudes'] as List;
          invitados = r['invitados'] as List;
          amigos = l;
          cargado = true;
        });
      });

  Future<void> hacer(String metodo, String ruta, [Map? cuerpo]) => intentar(() async {
        final r = await api(metodo, ruta, cuerpo);
        if (mounted && r is Map && r['mensaje'] != null) aviso(context, r['mensaje']);
        await cargar();
      });

  Future<void> vincular() => intentar(() async {
        await cerrarGoogle();
        final r = await api('POST', 'google/vincular', {'idToken': await tokenGoogle()});
        if (mounted) aviso(context, 'Vinculado: ${r['email']}');
        await cargar();
      });

  Future<void> quitar(Map c) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Quitar a ${c['display_name']}?'),
        content: const Text('Dejaréis de veros. Los mensajes no se borran.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (si == true) await hacer('DELETE', 'mis-contactos/${c['username']}');
  }

  Widget titulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      );

  Widget peticion(Map i) {
    final codigo = i['codigo'];
    final ajena = i['pedido_por'] != yo;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${i['email']}${ajena ? '\nLo pide ${i['nombre']}' : ''}'),
          if (codigo != null) SelectableText('Código: $codigo', style: const TextStyle(fontSize: 22, letterSpacing: 2)),
          if (codigo == null && !soyDueno) const Text('Esperando aprobación'),
          Wrap(spacing: 8, children: [
            if (codigo == null && soyDueno) ...[
              FilledButton(
                  onPressed: () => hacer('POST', 'invitados/responder', {'email': i['email'], 'aprueba': true}),
                  child: const Text('Aprobar')),
              OutlinedButton(
                  onPressed: () => hacer('POST', 'invitados/responder', {'email': i['email'], 'aprueba': true, 'familia': true}),
                  child: const Text('Aprobar como familia')),
            ],
            if (codigo != null)
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: 'Instala el Messenger, entra con ${i['email']} y escribe este código: $codigo'));
                  aviso(context, 'Invitación copiada.');
                },
                child: const Text('Copiar invitación'),
              ),
            TextButton(
                onPressed: () => hacer('POST', 'invitados/responder', {'email': i['email'], 'aprueba': false}),
                child: Text(codigo == null && soyDueno ? 'Rechazar' : 'Anular')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Amigos'), actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: cargar)]),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (cargado && miCorreo.isEmpty) ...[
              const Text('Vincula tu Gmail para que tus amigos puedan encontrarte y entrar con Google.'),
              FilledButton(onPressed: vincular, child: const Text('Vincular mi Gmail')),
            ],
            if (miCorreo.isNotEmpty) Text('Tu Gmail: $miCorreo'),
            titulo('Añadir un amigo'),
            TextField(
              controller: correo,
              autocorrect: false,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'su correo@gmail.com'),
            ),
            if (soyDueno)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Si es nuevo, es de la familia'),
                value: familia,
                onChanged: (v) => setState(() => familia = v),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => hacer('POST', 'amigos', {'email': correo.text, 'familia': familia}),
              child: const Text('Añadir'),
            ),
            if (solicitudes.isNotEmpty) titulo('Quieren ser tus amigos'),
            for (final s in solicitudes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${s['display_name']}'),
                subtitle: Text('${s['email'] ?? ''}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: 'Aceptar',
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: () => hacer('POST', 'amigos/responder', {'username': s['username'], 'acepta': true})),
                  IconButton(
                      tooltip: 'Rechazar',
                      icon: const Icon(Icons.cancel, color: Colors.red),
                      onPressed: () => hacer('POST', 'amigos/responder', {'username': s['username'], 'acepta': false})),
                ]),
              ),
            if (invitados.isNotEmpty) titulo('Invitaciones'),
            for (final i in invitados) peticion(i as Map),
            titulo('Mis amigos'),
            for (final c in amigos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${c['display_name']}'),
                subtitle: soyDueno && c['familia'] == 1 ? const Text('familia') : null,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (soyDueno)
                    IconButton(
                      tooltip: 'Familia',
                      icon: Icon(c['familia'] == 1 ? Icons.home : Icons.home_outlined),
                      onPressed: () => hacer('PUT', 'mis-contactos/${c['username']}/familia', {'familia': c['familia'] != 1}),
                    ),
                  IconButton(tooltip: 'Quitar', icon: const Icon(Icons.person_remove), onPressed: () => quitar(c as Map)),
                ]),
              ),
          ]),
        ),
      );
}
