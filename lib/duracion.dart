import 'package:flutter/material.dart';

// Barras de minutos, horas y días. Devuelve segundos (0 = desactivar) o null si se cancela.
Future<int?> elegirDuracion(BuildContext context, String titulo, {int inicial = 0, bool apagar = false}) {
  var d = inicial ~/ 86400, h = inicial % 86400 ~/ 3600, m = inicial % 3600 ~/ 60;
  if (d > 30) d = 30;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, poner) {
      final total = d * 86400 + h * 3600 + m * 60;
      Widget barra(String nombre, int v, int max, void Function(int) f) => Column(children: [
            Text('$nombre: $v', style: const TextStyle(fontWeight: FontWeight.bold)),
            Slider(value: v.toDouble(), max: max.toDouble(), divisions: max, label: '$v', onChanged: (x) => poner(() => f(x.round()))),
          ]);
      return AlertDialog(
        title: Text(titulo),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final o in const [(0, 0, 15), (0, 1, 0), (0, 8, 0), (1, 0, 0), (7, 0, 0)])
                ActionChip(
                    label: Text(o.$1 > 0 ? '${o.$1} d' : o.$2 > 0 ? '${o.$2} h' : '${o.$3} min'),
                    onPressed: () => poner(() => (d, h, m) = o)),
            ]),
            const SizedBox(height: 8),
            barra('Minutos', m, 60, (x) => m = x),
            barra('Horas', h, 23, (x) => h = x),
            barra('Días', d, 30, (x) => d = x),
            Text('Total: $d d, $h h, $m min'),
          ]),
        ),
        actions: [
          if (apagar) TextButton(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Desactivar')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: total == 0 ? null : () => Navigator.pop(ctx, total), child: const Text('Aceptar')),
        ],
      );
    }),
  );
}
