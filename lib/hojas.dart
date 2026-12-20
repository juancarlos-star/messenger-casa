import 'package:flutter/material.dart';

// Ventanitas que suben desde abajo con el estilo de Windows Live Messenger
// (las usan "Compartir / Enviar archivo" y "Juegos de Messenger").

const _cabecera = [Color(0xFFC6EAFA), Color(0xFFB0E4FA), Color(0xFF99DAF8), Color(0xFF7ACFF4), Color(0xFFA9E0F5), Color(0xFFF1F6FA)];

Future<T?> hojaWlm<T>(
  BuildContext c, {
  required String titulo,
  required Color colorTitulo,
  String? imagenTitulo, // imagen con el logo y el título (assets/imagenes/<nombre>.png)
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
                  if (imagenTitulo != null)
                    Expanded(child: Align(alignment: Alignment.centerLeft, child: Image.asset('assets/imagenes/$imagenTitulo.png', height: 32, fit: BoxFit.contain, alignment: Alignment.centerLeft)))
                  else ...[
                    Image.asset('assets/imagenes/ic_wlm.png', width: 32, height: 32),
                    const SizedBox(width: 10),
                    Expanded(child: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: colorTitulo, fontSize: 19, fontWeight: FontWeight.w500))),
                  ],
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

// ---------- Ventana con marco azul-verdoso de Windows Live (grabaciones, invitar) ----------
const azulTitulo = Color(0xFF0E4B7F);

class LogoWindowsLive extends StatelessWidget {
  final double tam;
  const LogoWindowsLive({super.key, this.tam = 22});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(tam, tam), painter: _PintaLogo());
}

class _PintaLogo extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final a = s.width * .46, g = s.width * .08;
    final cols = [const Color(0xFFF25022), const Color(0xFF7FBA00), const Color(0xFF00A4EF), const Color(0xFFFFB900)];
    for (var i = 0; i < 4; i++) {
      final x = (i % 2) * (a + g), y = (i ~/ 2) * (a + g);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, a, a), const Radius.circular(2)), Paint()..color = cols[i]);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class BotonWlm extends StatelessWidget {
  final String texto;
  final bool azul;
  final VoidCallback? alTocar;
  const BotonWlm(this.texto, {super.key, this.azul = false, this.alTocar});
  @override
  Widget build(BuildContext context) {
    final cols = azul
        ? const [Color(0xFFEAF5FD), Color(0xFFC9E4F8), Color(0xFFB4D8F1), Color(0xFFCFE8F8)]
        : const [Color(0xFFF6F8FA), Color(0xFFDDE3E8), Color(0xFFCBD3DA), Color(0xFFDEE4E9)];
    return Opacity(
      opacity: alTocar == null ? .5 : 1,
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 42,
          constraints: const BoxConstraints(minWidth: 104),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: azul ? const Color(0xFF5B9CC6) : const Color(0xFF8C98A2), width: 1.3),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols, stops: const [0, .5, .52, 1]),
          ),
          child: Text(texto, style: const TextStyle(fontSize: 18, color: Color(0xFF14283A))),
        ),
      ),
    );
  }
}

// Marco de la ventana: barra superior, cuerpo claro y pie con el logo de Windows Live
class VentanaWlm extends StatelessWidget {
  final Widget cuerpo;
  final String? textoPie;
  final List<Widget> botones;
  final bool expandir;
  final VoidCallback? alCerrar;
  final String? logo; // imagen de título que sustituye al muñequito de la barra
  final double? logoPie; // alto del logo Windows Live del pie (más pequeño si hace falta sitio)
  const VentanaWlm({super.key, required this.cuerpo, this.textoPie, this.botones = const [], this.expandir = true, this.alCerrar, this.logo, this.logoPie});

  @override
  Widget build(BuildContext context) {
    final interior = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8FCFE), Color(0xFFE6F1F8)])),
        child: Column(mainAxisSize: expandir ? MainAxisSize.max : MainAxisSize.min, children: [
          expandir ? Expanded(child: cuerpo) : Flexible(child: cuerpo),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: const BoxDecoration(color: Color(0xFFD7E8F1), border: Border(top: BorderSide(color: Color(0xFFBBD3E0)))),
            child: Row(children: [
              logoPie != null ? Image.asset('assets/imagenes/pf_wl.png', height: logoPie, fit: BoxFit.contain) : Image.asset('assets/imagenes/logo_wl.png', height: 24, fit: BoxFit.contain),
              if (textoPie != null) ...[
                Container(width: 1, height: 22, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0xFF9FB6C4)),
                Flexible(child: Text(textoPie!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, color: Color(0xFF3F4B55)))),
              ],
              const Spacer(),
              for (var i = 0; i < botones.length; i++) ...[if (i > 0) const SizedBox(width: 8), botones[i]],
            ]),
          ),
        ]),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0F6F87)),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF67AEC2), Color(0xFF1184A0), Color(0xFF439CB3)]),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      padding: const EdgeInsets.fromLTRB(7, 0, 7, 7),
      child: Column(mainAxisSize: expandir ? MainAxisSize.max : MainAxisSize.min, children: [
        SizedBox(
          height: logo != null ? 46 : 32,
          child: Row(children: [
            const SizedBox(width: 6),
            if (logo != null)
              Image.asset('assets/imagenes/$logo.png', height: 36, fit: BoxFit.contain, filterQuality: FilterQuality.high)
            else
              Image.asset('assets/imagenes/ic_wlm.png', width: 20, height: 20),
            const Spacer(),
            if (alCerrar != null)
              InkWell(
                onTap: alCerrar,
                child: Container(
                  width: 40,
                  height: 22,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: const Color(0xFF7A2A22)),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE8A79B), Color(0xFFD0503F), Color(0xFFB83A2A), Color(0xFFD9705E)], stops: [0, .45, .5, 1]),
                  ),
                  child: const Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
          ]),
        ),
        expandir ? Expanded(child: interior) : Flexible(child: interior),
      ]),
    );
  }
}

// Cuadro verde con cristal donde va el icono grande de la cabecera
class CuadroWlm extends StatelessWidget {
  final Widget hijo;
  const CuadroWlm(this.hijo, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 84,
        height: 84,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF3F8F32)),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9BE58B), Color(0xFF4FB03F)]),
        ),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white70),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7F9FA), Color(0xFFD3DCE3)]),
          ),
          child: hijo,
        ),
      );
}

class CabeceraWlm extends StatelessWidget {
  final Widget cuadro;
  final String titulo, subtitulo;
  final Widget? junto, derecha;
  const CabeceraWlm({super.key, required this.cuadro, required this.titulo, required this.subtitulo, this.junto, this.derecha});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          cuadro,
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(titulo, maxLines: 2, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: azulTitulo))),
                if (junto != null) ...[const SizedBox(width: 6), junto!],
              ]),
              const SizedBox(height: 3),
              Text(subtitulo, style: const TextStyle(fontSize: 16, color: Color(0xFF2F3B46))),
            ]),
          ),
          if (derecha != null) derecha!,
        ]),
      );
}
