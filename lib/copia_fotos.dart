// Copia automática de fotos y vídeos al NAS cuando hay wifi
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

final estadoCopia = ValueNotifier<String>('');
Timer? _reloj;
bool _copiando = false;

void iniciarCopia() {
  _reloj?.cancel();
  _reloj = Timer.periodic(const Duration(minutes: 15), (_) => copiarAhora());
  Future.delayed(const Duration(seconds: 20), copiarAhora);
}

Future<bool> _hayWifi() async {
  try {
    final redes = await NetworkInterface.list(type: InternetAddressType.IPv4);
    return redes.any((r) => r.name.startsWith('wlan'));
  } catch (_) {
    return false;
  }
}

Future<void> copiarAhora() async {
  if (_copiando || token.isEmpty) return;
  _copiando = true;
  try {
    final p = await SharedPreferences.getInstance();
    final desde = p.getInt('copiaDesde_$yo');
    if (desde == null) return; // desactivada
    if (!await _hayWifi()) {
      estadoCopia.value = 'Esperando a tener wifi';
      return;
    }
    if (!(await PhotoManager.requestPermissionExtend()).hasAccess) {
      estadoCopia.value = 'Falta el permiso de fotos y vídeos';
      return;
    }
    final albumes = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: true,
      filterOption: FilterOptionGroup(orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)]),
    );
    var copiadas = 0, fallos = 0, seguidos = 0;
    estadoCopia.value = 'Revisando...';
    for (var pagina = 0; albumes.isNotEmpty; pagina++) {
      final lote = await albumes.first.getAssetListPaged(page: pagina, size: 100);
      if (lote.isEmpty) break;
      final porClave = {
        for (final a in lote)
          if (a.createDateTime.millisecondsSinceEpoch >= desde) '${a.id}_${a.createDateTime.millisecondsSinceEpoch}': a
      };
      if (porClave.isEmpty) continue;
      final r = await api('POST', 'fotos/faltan', {'claves': porClave.keys.toList()});
      for (final clave in (r['faltan'] as List).cast<String>()) {
        // Se comprueba antes de cada archivo: si se apaga o se va el wifi, se para
        if (p.getInt('copiaDesde_$yo') == null || !await _hayWifi()) {
          estadoCopia.value = 'Copia en pausa';
          return;
        }
        final a = porClave[clave]!;
        try {
          final File? f = await a.originFile;
          if (f == null) throw 'sin archivo';
          final nombre = f.path.split('/').last;
          estadoCopia.value = 'Copiando $nombre';
          await subirArchivo('POST', 'fotos', f.path, nombre, {'clave': clave, 'fecha': '${a.createDateTime.millisecondsSinceEpoch}'});
          copiadas++;
          seguidos = 0;
        } catch (e) {
          fallos++;
          if (++seguidos >= 3) {
            estadoCopia.value = 'Copia detenida: $e';
            return;
          }
        }
      }
      await PhotoManager.clearFileCache(); // no llenar el móvil con copias temporales
    }
    estadoCopia.value = 'Al día. Copiados ahora: $copiadas${fallos > 0 ? '. No se pudieron copiar: $fallos' : ''}';
  } catch (e) {
    estadoCopia.value = 'No se pudo copiar: $e';
  } finally {
    _copiando = false;
  }
}

class CopiaFotos extends StatefulWidget {
  const CopiaFotos({super.key});
  @override
  State<CopiaFotos> createState() => _CopiaFotos();
}

class _CopiaFotos extends State<CopiaFotos> {
  bool activa = false, antiguas = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final d = p.getInt('copiaDesde_$yo');
      if (mounted) {
        setState(() {
          activa = d != null;
          antiguas = d == 0;
        });
      }
    });
  }

  Future<void> guardar(bool si, bool viejas) async {
    final p = await SharedPreferences.getInstance();
    if (si) {
      // Cambiar "antiguas" o activar de nuevo fija desde qué fecha se copia
      await p.setInt('copiaDesde_$yo', viejas ? 0 : DateTime.now().millisecondsSinceEpoch);
    } else {
      await p.remove('copiaDesde_$yo');
    }
    if (!mounted) return;
    setState(() {
      activa = si;
      antiguas = viejas;
    });
    estadoCopia.value = '';
    if (si) copiarAhora();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Copia de fotos y vídeos')),
        body: ListView(children: [
          SwitchListTile(title: const Text('Copiar al NAS con wifi'), value: activa, onChanged: (v) => guardar(v, antiguas)),
          SwitchListTile(title: const Text('Incluir las que ya tengo'), value: antiguas, onChanged: activa ? (v) => guardar(true, v) : null),
          ListTile(leading: const Icon(Icons.sync), title: const Text('Copiar ahora'), enabled: activa, onTap: copiarAhora),
          ValueListenableBuilder<String>(
            valueListenable: estadoCopia,
            builder: (_, t, __) => Padding(padding: const EdgeInsets.all(16), child: Text(t)),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Copia mientras la app está abierta o en segundo plano. No borra nada del móvil.'),
          ),
        ]),
      );
}
