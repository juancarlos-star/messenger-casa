import 'package:flutter/material.dart';
import 'hojas.dart';
import 'main.dart';
import 'presencia.dart';

/// Ventana "Invitar a la conversación": lista con casillas "Agregar". Devuelve los contactos marcados
/// (o null si se cancela). [excluir] son los que ya están en la conversación (no se muestran).
Future<List<Map>?> elegirInvitados(BuildContext context, Set<String> excluir) =>
    showDialog<List<Map>>(context: context, builder: (_) => _VentanaInvitar(excluir));

class _VentanaInvitar extends StatefulWidget {
  final Set<String> excluir;
  const _VentanaInvitar(this.excluir);
  @override
  State<_VentanaInvitar> createState() => _VentanaInvitarState();
}

class _VentanaInvitarState extends State<_VentanaInvitar> {
  List<Map>? usuarios;
  bool fallo = false;
  final marcados = <String>{};
  String filtro = '';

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

  String textoEstado(String s) => switch (s) {
        'available' => 'Disponible',
        'busy' => 'Ocupado',
        'away' => 'Ausente',
        _ => 'Desconectado',
      };

  // Con foto: la foto con su marco de estado. Sin foto: el muñequito según el estado
  Widget foto(Map c, String estado) {
    final conFoto = ((c['avatar'] ?? 0) as int) != 0;
    if (conFoto) return Avatar('${c['username']}', c['avatar'] as int, 68, estado);
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borde, width: 2),
      ),
      alignment: Alignment.center,
      child: IconoEstado(estado, tam: 48),
    );
  }

  Widget tarjeta(Map c) {
    final u = '${c['username']}';
    final estado = '${c['status']}';
    final marcado = marcados.contains(u);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => marcado ? marcados.remove(u) : marcados.add(u)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: marcado ? const Color(0xFF5B9CC6) : const Color(0xFFC3D8E8), width: marcado ? 1.8 : 1.2),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEFF7FD), Color(0xFFDCEAF6)]),
        ),
        child: Row(children: [
          foto(c, estado),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconoEstado(estado, tam: 22),
                const SizedBox(width: 6),
                Flexible(child: Text('${c['display_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Color(0xFF111111)))),
              ]),
              Text(textoEstado(estado), style: const TextStyle(fontSize: 16, color: Color(0xFF4A5560))),
              const SizedBox(height: 2),
              Row(children: [
                SizedBox(
                  width: 26,
                  height: 26,
                  child: Checkbox(
                    value: marcado,
                    visualDensity: VisualDensity.compact,
                    onChanged: (v) => setState(() => v == true ? marcados.add(u) : marcados.remove(u)),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Agregar', style: TextStyle(fontSize: 18, color: Color(0xFF1A1F24))),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = usuarios;
    final visibles = l?.where((c) => '${c['display_name']}'.toLowerCase().contains(filtro.toLowerCase())).toList() ?? [];
    Widget lista;
    if (fallo) {
      lista = const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('No se pudo cargar la lista de usuarios.')));
    } else if (l == null) {
      lista = const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));
    } else if (visibles.isEmpty) {
      lista = Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(l.isEmpty ? 'No hay más usuarios para invitar.' : 'No hay contactos con ese nombre.', textAlign: TextAlign.center)));
    } else {
      lista = ListView(shrinkWrap: true, padding: const EdgeInsets.all(8), children: [for (final c in visibles) tarjeta(c)]);
    }
    final alto = MediaQuery.of(context).size.height;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: alto * .88),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: VentanaWlm(
            expandir: false,
            alCerrar: () => Navigator.pop(context),
            botones: [
              BotonWlm('Invitar', azul: true, alTocar: marcados.isEmpty ? null : () => Navigator.pop(context, [for (final c in (l ?? <Map>[])) if (marcados.contains('${c['username']}')) c])),
              BotonWlm('Cancelar', alTocar: () => Navigator.pop(context)),
            ],
            cuerpo: Column(mainAxisSize: MainAxisSize.min, children: [
              CabeceraWlm(
                cuadro: CuadroWlm(Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                  Image.asset('assets/imagenes/ic_wlm.png'),
                  const Positioned(right: -2, bottom: -2, child: Icon(Icons.add_box, size: 24, color: Color(0xFF3FA52C))),
                ])),
                titulo: 'Invitar a la conversación',
                subtitulo: 'Selecciona los contactos que deseas agregar a esta conversación',
              ),
              Flexible(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F9FD),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFB7D0E2), width: 1.2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: lista,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: SizedBox(
                  height: 46,
                  child: TextField(
                    onChanged: (v) => setState(() => filtro = v),
                    style: const TextStyle(fontSize: 18),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Buscar contacto...',
                      hintStyle: const TextStyle(color: Color(0xFF6B7B8B), fontSize: 18),
                      suffixIcon: const Icon(Icons.search, size: 26, color: Color(0xFF3E6E96)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFB7D0E2), width: 1.2)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFB7D0E2), width: 1.2)),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
