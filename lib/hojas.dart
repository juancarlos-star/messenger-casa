import 'package:flutter/material.dart';

// Ventanitas que suben desde abajo con el estilo de Windows Live Messenger
// (las usan "Compartir / Enviar archivo" y "Juegos de Messenger").

const _cabecera = [Color(0xFFC6EAFA), Color(0xFFB0E4FA), Color(0xFF99DAF8), Color(0xFF7ACFF4), Color(0xFFA9E0F5), Color(0xFFF1F6FA)];

Future<T?> hojaWlm<T>(
  BuildContext c, {
  required String titulo,
  required Color colorTitulo,
  required List<Widget> Function(BuildContext hoja) filas,
}) =>
    showModalBottomSheet<T>(
      context: c,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x800D2135),
      elevation: 0,
      builder: (hoja) {
        final abajo = MediaQuery.of(hoja).viewPadding.bottom;
        return MediaQuery(
          data: MediaQuery.of(hoja).copyWith(textScaler: TextScaler.noScaling),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              border: Border.all(color: const Color(0xFF8FB3CC), width: 1),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8FCFF), Color(0xFFE1F0F7)]),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                height: 52,
                padding: const EdgeInsets.only(left: 12, right: 4),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _cabecera, stops: [0, .12, .35, .6, .82, 1]),
                ),
                child: Row(children: [
                  Image.asset('assets/imagenes/ic_wlm.png', width: 32, height: 32),
                  const SizedBox(width: 10),
                  Expanded(child: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: colorTitulo, fontSize: 19, fontWeight: FontWeight.w500))),
                  IconButton(onPressed: () => Navigator.pop(hoja), icon: const Icon(Icons.close, color: Color(0xFF1C3B52), size: 26)),
                ]),
              ),
              ...filas(hoja),
              SizedBox(height: abajo),
            ]),
          ),
        );
      },
    );

// Una fila de la ventanita: icono, título y (opcional) subtítulo y flecha
class FilaHoja extends StatelessWidget {
  final String icono, titulo;
  final String? subtitulo;
  final VoidCallback alTocar;
  final VoidCallback? alPresionar;
  final bool resaltada, ultima, grande;
  const FilaHoja(this.icono, this.titulo, this.alTocar,
      {super.key, this.subtitulo, this.alPresionar, this.resaltada = false, this.ultima = false, this.grande = false});

  @override
  Widget build(BuildContext context) {
    final fila = Row(children: [
      Image.asset('assets/imagenes/$icono.png', width: grande ? 50 : 38, height: grande ? 50 : 38),
      SizedBox(width: grande ? 14 : 16),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(titulo, style: TextStyle(fontSize: grande ? 19 : 18, fontWeight: grande ? FontWeight.w600 : FontWeight.w400, color: const Color(0xFF1A1F24))),
          if (subtitulo != null) Padding(padding: const EdgeInsets.only(top: 1), child: Text(subtitulo!, style: const TextStyle(fontSize: 15, color: Color(0xFF5E6B76)))),
        ]),
      ),
      if (grande) const Icon(Icons.chevron_right, color: Color(0xFF4F5D69), size: 28),
    ]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: alPresionar == null ? null : (_) => alPresionar!(),
        child: InkWell(
          onTap: alTocar,
          child: Container(
            height: grande ? 76 : 58,
            margin: resaltada ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2) : EdgeInsets.zero,
            padding: EdgeInsets.symmetric(horizontal: resaltada ? 10 : 16),
            decoration: resaltada
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFC5D6E2), width: 1.2),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFCFEFF), Color(0xFFEAF4F9)]),
                  )
                : null,
            child: fila,
          ),
        ),
      ),
      if (!ultima && !resaltada) Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 14), color: const Color(0xFFD9E5EC)),
    ]);
  }
}
