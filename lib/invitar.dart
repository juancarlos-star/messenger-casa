import 'package:flutter/material.dart';
import 'main.dart';
import 'presencia.dart';

/// Personas invitadas a cada conversación (se conservan mientras la app está abierta).
final invitadosChat = <String, List<Map>>{};

/// Ventana "Invitar": cuadros con la foto de cada usuario. Devuelve el que se toque.
/// [excluir] son los que ya están en la conversación (no se muestran).
Future<Map?> elegirInvitado(BuildContext context, Set<String> excluir) =>
    showDialog<Map>(context: context, builder: (_) => _VentanaInvitar(excluir));

class _VentanaInvitar extends StatefulWidget {
  final Set<String> excluir;
  const _VentanaInvitar(this.excluir);
  @override
  State<_VentanaInvitar> createState() => _VentanaInvitarState();
}

class _VentanaInvitarState extends State<_VentanaInvitar> {
  List<Map>? usuarios;
  bool fallo = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final r = await api('GET', 'contacts') as List;
      final l = r
          .cast<Map>()
          .where((c) => !widget.excluir.contains(c['username']) && c['blocked'] != true)
          .toList()
        ..sort((a, b) {
          final ca = a['status'] == 'offline' ? 1 : 0, cb = b['status'] == 'offline' ? 1 : 0;
          if (ca != cb) return ca.compareTo(cb);
          return '${a['display_name']}'.toLowerCase().compareTo('${b['display_name']}'.toLowerCase());
        });
      if (mounted) setState(() => usuarios = l);
    } catch (_) {
      if (mounted) setState(() => fallo = true);
    }
  }

  // Con foto: la foto con su marco de estado. Sin foto: el muñequito según el estado
  // (gris = desconectado, verde con reloj = ausente, verde = conectado).
  Widget cuadro(Map c) {
    final estado = '${c['status']}';
    final conFoto = ((c['avatar'] ?? 0) as int) != 0;
    final nombre = '${c['display_name']}';
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Navigator.pop(context, c),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          conFoto
              ? Avatar('${c['username']}', c['avatar'] as int, 72, estado)
              : Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borde, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: IconoEstado(estado, tam: 52),
                ),
          const SizedBox(height: 4),
          Text(nombre,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: estado == 'offline' ? const Color(0xFF7D8791) : const Color(0xFF111111))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = usuarios;
    Widget cuerpo;
    if (fallo) {
      cuerpo = const Center(child: Text('No se pudo cargar la lista de usuarios.'));
    } else if (l == null) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (l.isEmpty) {
      cuerpo = const Center(child: Text('No hay más usuarios para invitar.', textAlign: TextAlign.center));
    } else {
      cuerpo = GridView.count(
        crossAxisCount: 3,
        childAspectRatio: .82,
        shrinkWrap: true,
        children: [for (final c in l) cuadro(c)],
      );
    }
    return AlertDialog(
      backgroundColor: celeste,
      title: const Text('Invitar a la conversación', style: TextStyle(fontSize: 18, color: azulOscuro)),
      content: SizedBox(width: double.maxFinite, height: 300, child: cuerpo),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar'))],
    );
  }
}
