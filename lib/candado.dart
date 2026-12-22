import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'llamada.dart';

// Bloqueo de la app con la huella o el PIN del móvil
const _canal = MethodChannel('msn/apps');
const _margen = Duration(seconds: 30);

final bloqueada = ValueNotifier<bool>(false);
bool candadoActivo = false;
bool _autenticando = false;
DateTime? _salida;

Future<void> iniciarCandado() async {
  candadoActivo = (await SharedPreferences.getInstance()).getBool('candado') ?? false;
  bloqueada.value = candadoActivo;
}

Future<String> _pedir() async {
  if (_autenticando) return 'no';
  _autenticando = true;
  try {
    return await _canal.invokeMethod<String>('candado') ?? 'no';
  } catch (_) {
    return 'no';
  } finally {
    _autenticando = false;
  }
}

// Se llama al salir de la app (no al elegir una foto ni durante una llamada)
void candadoAlSalir() {
  if (!candadoActivo || _autenticando || bloqueada.value) return;
  _salida = DateTime.now();
  bloqueada.value = true;
}

// Si se vuelve antes de 30 segundos no se pide nada
void candadoAlVolver() {
  final s = _salida;
  _salida = null;
  if (s != null && DateTime.now().difference(s) < _margen) bloqueada.value = false;
}

// Activa o desactiva; siempre pide la huella o el PIN. Devuelve el texto del aviso
Future<String> cambiarCandado() async {
  final r = await _pedir();
  if (r == 'sin_bloqueo') return 'Primero pon un PIN, patrón o huella en los Ajustes del móvil.';
  if (r != 'ok') return 'No se cambió el bloqueo.';
  candadoActivo = !candadoActivo;
  await (await SharedPreferences.getInstance()).setBool('candado', candadoActivo);
  return candadoActivo ? 'Bloqueo activado.' : 'Bloqueo desactivado.';
}

// Tapa toda la app mientras está bloqueada. Las llamadas se ven sin desbloquear
class Candado extends StatefulWidget {
  final Widget hijo;
  final bool Function() conSesion;
  const Candado({super.key, required this.hijo, required this.conSesion});
  @override
  State<Candado> createState() => _Candado();
}

class _Candado extends State<Candado> with WidgetsBindingObserver {
  Timer? reloj;

  bool get tapar => bloqueada.value && !enLlamada && widget.conSesion();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    bloqueada.addListener(_cambio);
    // enLlamada no avisa de sus cambios: se revisa mientras está bloqueada
    reloj = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (bloqueada.value && mounted) setState(() {});
    });
    _pedirPronto();
  }

  @override
  void dispose() {
    reloj?.cancel();
    bloqueada.removeListener(_cambio);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _cambio() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed && !_autenticando) _pedirPronto();
  }

  // Pequeña espera para que una llamada entrante aparezca antes que la petición de huella
  void _pedirPronto() => Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted && tapar && WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) desbloquear();
      });

  Future<void> desbloquear() async {
    final r = await _pedir();
    // Si ya no hay bloqueo en el móvil, no se deja la app encerrada
    if (r == 'ok' || r == 'sin_bloqueo') bloqueada.value = false;
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        // La app sigue funcionando debajo, pero no se puede tocar ni leer
        ExcludeSemantics(excluding: tapar, child: widget.hijo),
        if (tapar)
          Positioned.fill(
            child: Material(
              color: const Color(0xFFDCEBF9),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock, size: 72, color: Color(0xFF1D3A5C)),
                  const SizedBox(height: 16),
                  const Text('Messenger bloqueado', style: TextStyle(fontSize: 20, color: Color(0xFF0B2A47))),
                  const SizedBox(height: 24),
                  FilledButton.icon(onPressed: desbloquear, icon: const Icon(Icons.fingerprint), label: const Text('Desbloquear')),
                ]),
              ),
            ),
          ),
      ]);
}
