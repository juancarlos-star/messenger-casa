// Silenciar un chat 8 horas, una semana o siempre. El servidor deja de mandar los avisos;
// aquí se guarda una copia para no hacer sonar nada con la app abierta.
import 'package:flutter/material.dart';
import 'main.dart';

// chat -> hora en milisegundos hasta la que está silenciado (0 = siempre)
final silencios = ValueNotifier<Map<String, int>>({});

bool estaSilenciado(Object? chat) {
  final h = silencios.value['$chat'];
  return h != null && (h == 0 || h > DateTime.now().millisecondsSinceEpoch);
}

Future<void> cargarSilencios() async {
  try {
    final r = await api('GET', 'silencios') as Map;
    silencios.value = {for (final e in r.entries) '${e.key}': (e.value as num).toInt()};
  } catch (_) {} // sin conexión se conserva lo que había
}

String? _estado(String chat) {
  if (!estaSilenciado(chat)) return null;
  final h = silencios.value[chat]!;
  if (h == 0) return 'Silenciado para siempre';
  final d = DateTime.fromMillisecondsSinceEpoch(h);
  return 'Silenciado hasta el ${d.day}/${d.month} a las ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}

Future<void> menuSilenciar(BuildContext context, String chat) async {
  ListTile fila(BuildContext c, IconData i, String t, int v) => ListTile(leading: Icon(i, color: azul), title: Text(t), onTap: () => Navigator.pop(c, v));
  final estado = _estado(chat);
  final s = await showModalBottomSheet<int>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (estado != null) Padding(padding: const EdgeInsets.all(14), child: Text(estado, style: const TextStyle(fontWeight: FontWeight.bold))),
        fila(c, Icons.timelapse, 'Silenciar 8 horas', 8 * 3600),
        fila(c, Icons.date_range, 'Silenciar una semana', 7 * 86400),
        fila(c, Icons.notifications_off, 'Silenciar siempre', 0),
        if (estado != null) fila(c, Icons.notifications_active, 'Quitar el silencio', -1),
      ]),
    ),
  );
  if (s == null || !context.mounted) return;
  try {
    await api('PUT', 'silencios/$chat', {'segundos': s});
    await cargarSilencios();
    if (context.mounted) aviso(context, s == -1 ? 'Avisos activados' : 'Chat silenciado');
  } catch (e) {
    if (context.mounted) aviso(context, e);
  }
}
