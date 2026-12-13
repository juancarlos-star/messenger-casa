import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'llamada.dart';
import 'main.dart';
import 'wlm.dart';

/// true mientras este teléfono tiene conexión con el servidor.
final hayConexion = ValueNotifier<bool>(true);

/// Tiempo sin tocar la pantalla para pasar a "Ausente".
const esperaDescanso = Duration(minutes: 2);

Timer? _reloj;
bool _autoAusente = false; // el "Ausente" lo puso la app, no la persona
bool _volviendo = false;
int _gen = 0; // cada vez que se abre la app sube: anula un "Ausente" que estuviera a medias

Future<void> iniciarPresencia() async {
  final p = await SharedPreferences.getInstance();
  _autoAusente = p.getBool('autoAusente') ?? false;
  actividad();
  alAbrir();
}

/// Al abrir la app (o volver a ella) pasa a Disponible si estaba en Ausente.
/// Ocupado e Invisible no se tocan: los eligió la persona.
Future<void> alAbrir() async {
  _gen++;
  if (token.isEmpty) return;
  _reloj?.cancel();
  _reloj = Timer(esperaDescanso, _descansar);
  try {
    final me = await api('GET', 'me');
    if (me['status'] == 'away') await _poner('available');
    await _marcar(false);
  } catch (_) {
    // Sin conexión: se reintenta al volver a abrir o al reconectar
  }
}

/// Se llama al abrir la app y cada vez que la persona escribe o envía algo.
void actividad() {
  _reloj?.cancel();
  if (token.isEmpty) return;
  _reloj = Timer(esperaDescanso, _descansar);
  if (_autoAusente) _volver();
}

/// Al recuperar la conexión, quita un descanso automático que haya quedado puesto.
void actividadPendiente() {
  if (_autoAusente && (_reloj?.isActive ?? false)) _volver();
}

/// Al elegir un estado a mano o iniciar/cerrar sesión, manda lo elegido.
Future<void> olvidarAutoAusente() async {
  await _marcar(false);
}

/// La app deja de verse (otra app, pantalla apagada...): pasa a Ausente al momento.
Future<void> alSegundoPlano() async {
  _reloj?.cancel();
  await _descansar();
}

void detenerPresencia() {
  _reloj?.cancel();
  olvidarAutoAusente();
}

Future<void> _marcar(bool v) async {
  _autoAusente = v;
  (await SharedPreferences.getInstance()).setBool('autoAusente', v);
}

Future<void> _poner(String estado) async {
  await api('PUT', 'me', {'status': estado});
  miEstado = estado;
  // Refresca los muñequitos propios en pantalla
  eventos.add({'type': 'presence', 'user': {'username': yo, 'status': estado}});
}

Future<void> _descansar() async {
  if (token.isEmpty) return;
  final g = _gen;
  // En una llamada la pantalla no se toca, pero la persona está ahí
  if (enLlamada && (WidgetsBinding.instance.lifecycleState == null || WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)) {
    _reloj?.cancel();
    _reloj = Timer(esperaDescanso, _descansar);
    return;
  }
  try {
    final me = await api('GET', 'me');
    // Si la app se abrió mientras tanto, ya no toca descansar
    if (g != _gen) return;
    // Ocupado o Invisible no se tocan
    if (me['status'] != 'available') return;
    await _marcar(true);
    await _poner('away');
  } catch (_) {
    // Sin conexión: ya se muestra el muñequito gris
  }
}

Future<void> _volver() async {
  if (_volviendo) return;
  _volviendo = true;
  try {
    final me = await api('GET', 'me');
    if (me['status'] == 'away') await _poner('available');
    await _marcar(false);
  } catch (_) {
    // Se reintenta con la siguiente actividad o al reconectar
  }
  _volviendo = false;
}

/// Muñequito de estado de la lista de contactos y de la ventana de chat.
class IconoEstado extends StatelessWidget {
  final String estado;
  final double tam;
  const IconoEstado(this.estado, {this.tam = 24, super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: hayConexion,
        builder: (_, hay, __) {
          if (hay && estado == 'busy') return MunecoWlm('busy', tam: tam);
          final nombre = !hay || estado == 'offline' || estado == 'invisible'
              ? 'usuario_no_disponible_hd'
              : estado == 'away'
                  ? 'icono_descanso'
                  : 'usuario_disponible_hd';
          return Image.asset('assets/imagenes/$nombre.png', width: tam, height: tam, filterQuality: FilterQuality.medium);
        },
      );
}
