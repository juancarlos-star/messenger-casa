import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'llamada.dart';
import 'main.dart';

Future<bool> _ok(Permission p) async {
  final s = await p.status;
  return s.isGranted || s.isLimited;
}

/// Pide micrófono (y cámara si es videollamada) justo antes de llamar.
/// Devuelve null si todo está concedido, o el texto del problema.
Future<String?> permisosLlamada(bool video) async {
  final r = await [Permission.microphone, if (video) Permission.camera].request();
  final faltan = <String>[
    if (!(r[Permission.microphone]?.isGranted ?? false)) 'micrófono',
    if (video && !(r[Permission.camera]?.isGranted ?? false)) 'cámara',
  ];
  if (faltan.isEmpty) return null;
  return 'Falta el permiso de ${faltan.join(' y ')}. Actívalo en Ajustes > Aplicaciones > Messenger Casa > Permisos.';
}

/// Ventana que avisa del problema (el aviso pequeño de abajo desaparecía al cerrarse la llamada).
Future<void> errorLlamada(BuildContext c, String texto) => showDialog(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('No se pudo iniciar la llamada'),
        content: Text(texto),
        actions: [
          if (texto.contains('permiso')) TextButton(onPressed: () => openAppSettings(), child: const Text('Abrir ajustes')),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar')),
        ],
      ),
    );

Future<Map<String, bool>> _leer() async {
  Map? info;
  try {
    info = await nativo.invokeMapMethod<String, dynamic>('ajuste', 'info');
  } catch (_) {}
  return {
    'superponer': info?['superponer'] == true,
    'bateria': info?['bateria'] == true,
    'pantalla': info?['pantalla'] != false,
    'camara': await _ok(Permission.camera),
    'microfono': await _ok(Permission.microphone),
    'medios': await _ok(Permission.photos) && await _ok(Permission.videos),
  };
}

/// Ventanita de permisos que sale al abrir la app mientras falte alguno.
Future<void> guiaPermisos() async {
  try {
    final p = await SharedPreferences.getInstance();
    if (p.getBool('guiaPermisos') ?? false) return; // ya se mostró: no vuelve a salir sola
    final info = await nativo.invokeMapMethod<String, dynamic>('ajuste', 'info');
    final c = nav.currentContext;
    if (info == null || c == null || !c.mounted) return;
    final estado = await _leer();
    final todo = !estado.values.contains(false);
    if (todo) {
      await p.setBool('guiaPermisos', true);
      return;
    }
    await showDialog(
      context: c,
      barrierDismissible: false,
      builder: (d) => _Guia(info['xiaomi'] == true),
    );
    await p.setBool('guiaPermisos', true);
  } catch (_) {}
}

class _Guia extends StatefulWidget {
  final bool xiaomi;
  const _Guia(this.xiaomi);
  @override
  State<_Guia> createState() => _GuiaEstado();
}

class _GuiaEstado extends State<_Guia> {
  Map<String, bool> ok = {};
  AppLifecycleListener? ciclo;

  @override
  void initState() {
    super.initState();
    refrescar();
    // Al volver de la pantalla de Ajustes se actualizan las marcas
    ciclo = AppLifecycleListener(onResume: refrescar);
  }

  @override
  void dispose() {
    ciclo?.dispose();
    super.dispose();
  }

  Future<void> refrescar() async {
    final e = await _leer();
    if (mounted) setState(() => ok = e);
  }

  // Pide los permisos; si Android ya no deja preguntar, abre los ajustes de la app
  Future<void> pedir(List<Permission> lista) => sinSonido(() async {
        for (final p in lista) {
          if (await _ok(p)) continue;
          final s = await p.request();
          if (s.isPermanentlyDenied) {
            await openAppSettings();
            break;
          }
        }
        await refrescar();
      });

  Future<void> ajuste(String a) => sinSonido(() => nativo.invokeMethod('ajuste', a));

  Widget fila(String clave, String titulo, VoidCallback accion) {
    final listo = ok[clave] == true;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FilledButton.icon(
        style: listo ? FilledButton.styleFrom(backgroundColor: Colors.green.shade700) : null,
        onPressed: accion,
        icon: Icon(listo ? Icons.check_circle : Icons.circle_outlined),
        label: Text(titulo, textAlign: TextAlign.center),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Activa estos permisos'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Pulsa cada botón, acepta o activa la opción y vuelve atrás. En verde: ya está.'),
            fila('superponer', '1. Mostrar sobre otras apps', () => ajuste('superponer')),
            fila('camara', '2. Cámara', () => pedir([Permission.camera])),
            fila('microfono', '3. Micrófono', () => pedir([Permission.microphone])),
            fila('medios', '4. Fotos y vídeos', () => pedir([Permission.photos, Permission.videos])),
            fila('bateria', '5. Batería: elige «Sin restricciones»', () => ajuste('bateria')),
            fila('pantalla', '6. Llamadas con el móvil bloqueado: permitir notificaciones a pantalla completa', () => ajuste('pantalla')),
            if (widget.xiaomi) fila('x1', '7. Ventanas emergentes en segundo plano y Mostrar en pantalla de bloqueo', () => ajuste('segundo')),
            if (widget.xiaomi) fila('x2', '8. Inicio automático', () => ajuste('inicio')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Listo'))],
      );
}
