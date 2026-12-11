import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fuente y estilo con los que se ven los mensajes en este teléfono.
/// Usa fuentes que ya trae Android: no descarga nada.
class EstiloTexto {
  static const lista = <(String, String?)>[
    ('Clásica', null),
    ('Elegante', 'serif'),
    ('Máquina', 'serif-monospace'),
    ('Código', 'monospace'),
    ('Manuscrita', 'cursive'),
    ('Informal', 'casual'),
    ('Versalitas', 'sans-serif-smallcaps'),
  ];

  static int fuente = 0;
  static bool negrita = false, cursiva = false;

  static Future<void> cargar() async {
    final p = await SharedPreferences.getInstance();
    final f = p.getInt('fuente') ?? 0;
    fuente = f >= 0 && f < lista.length ? f : 0;
    negrita = p.getBool('negrita') ?? false;
    cursiva = p.getBool('cursiva') ?? false;
  }

  static Future<void> guardar() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('fuente', fuente);
    await p.setBool('negrita', negrita);
    await p.setBool('cursiva', cursiva);
  }

  static TextStyle aplicar(TextStyle base, {int? otra}) {
    final familia = lista[otra ?? fuente].$2;
    // La manuscrita se ve más pequeña, así que se agranda un poco
    final extra = familia == 'cursive' ? 3.0 : 0.0;
    return base.copyWith(
      fontFamily: familia,
      fontSize: (base.fontSize ?? 16) + extra,
      fontWeight: negrita ? FontWeight.bold : null,
      fontStyle: cursiva ? FontStyle.italic : null,
    );
  }
}

class PanelFuentes extends StatelessWidget {
  final VoidCallback alCambiar;
  const PanelFuentes({super.key, required this.alCambiar});

  static const _azul = Color(0xFF1B4A8A);
  static const _marcado = Color(0xFFD5E5F7);

  void _cambiar(VoidCallback cambio) {
    cambio();
    alCambiar();
    EstiloTexto.guardar();
  }

  Widget _opcion(String texto, TextStyle estilo, bool activa, VoidCallback tocar) => InkWell(
        onTap: tocar,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: activa ? _marcado : Colors.white,
            border: Border.all(color: activa ? _azul : const Color(0xFF9DB7D5)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(texto, style: estilo),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(fontSize: 15, color: Colors.black);
    return Container(
      height: 150,
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFF9DB7D5)), borderRadius: BorderRadius.circular(6)),
      child: SingleChildScrollView(
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < EstiloTexto.lista.length; i++)
            _opcion(EstiloTexto.lista[i].$1, EstiloTexto.aplicar(base, otra: i), i == EstiloTexto.fuente,
                () => _cambiar(() => EstiloTexto.fuente = i)),
          _opcion('Negrita', base.copyWith(fontWeight: FontWeight.bold), EstiloTexto.negrita,
              () => _cambiar(() => EstiloTexto.negrita = !EstiloTexto.negrita)),
          _opcion('Cursiva', base.copyWith(fontStyle: FontStyle.italic), EstiloTexto.cursiva,
              () => _cambiar(() => EstiloTexto.cursiva = !EstiloTexto.cursiva)),
        ]),
      ),
    );
  }
}
