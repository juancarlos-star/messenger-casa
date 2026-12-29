// Centro de funciones: todo lo nuevo en una sola pantalla, ordenado por grupos.
import 'calendario.dart';
import 'package:flutter/material.dart';
import 'album.dart';
import 'ayudas.dart';
import 'buscar_audios.dart';
import 'casa.dart';
import 'copia_fotos.dart';
import 'divertido.dart';
import 'escaner.dart';
import 'familia.dart';
import 'fondo_vivo.dart';
import 'guino_propio.dart';
import 'estado.dart';
import 'juntos.dart';
import 'llegada.dart';
import 'mas.dart';
import 'programar.dart';
import 'sos.dart';
import 'main.dart' show aviso, soyFamilia;
import 'notas.dart';
import 'pizarra.dart';
import 'recuerdos.dart';

class _F {
  final String nombre;
  final IconData icono;
  final Widget Function()? abrir; // null = todavía no está
  const _F(this.nombre, this.icono, [this.abrir]);
}

// El orden de los grupos coincide con las imágenes mf_barra0..6
final _grupos = <String, List<_F>>{
  'Mis cosas': [
    _F('Mis notas', Icons.note_alt, () => const Notas()),
    _F('Calendario y recordatorios', Icons.calendar_month, () => const Calendario()),
    _F('Compra y citas familiares', Icons.shopping_cart, () => const Casa()),
    _F('Álbum familiar', Icons.photo_album, () => const Album()),
  ],
  'Familia y seguridad': [
    _F('Botón SOS', Icons.sos, () => const Sos()),
    _F('Ya llegué', Icons.where_to_vote, () => const YaLlegue()),
    _F('Batería de la familia', Icons.battery_std, () => const Bateria()),
  ],
  'Hacer juntos': [
    _F('Ver juntos', Icons.live_tv, () => const Juntos()),
    _F('Música a la vez', Icons.headphones, () => const Juntos(musica: true)),
    _F('Pizarra en directo', Icons.draw, () => const AyudaPizarra()),
  ],
  'Recuerdos': [
    _F('Cápsula del tiempo', Icons.lock_clock, () => const Programar(capsula: true)),
    _F('Tal día como hoy', Icons.history, () => const TalDia()),
    _F('Buscar en audios', Icons.manage_search, () => const BuscarAudios()),
  ],
  'Chat y diversión': [
    _F('Fábrica de guiños', Icons.auto_fix_high, () => const Fabrica()),
    _F('Palabras con animación', Icons.celebration, () => const Palabras()),
    _F('Voces divertidas', Icons.record_voice_over, () => const VocesDivertidas()),
    _F('Foto a pegatina', Icons.content_cut, () => const Pegatina()),
    _F('Fondo vivo', Icons.wb_twilight, () => const AjustesFondo()),
    _F('Mensajes programados', Icons.schedule_send, () => const Programar()),
    _F('Guardar para después', Icons.bookmark, () => const Guardados()),
    _F('Lector en voz alta', Icons.volume_up, () => const Lector()),
  ],
  'Documentos y dinero': [
    _F('Escáner a PDF', Icons.document_scanner, () => const Escaner()),
    _F('Carpeta de documentos', Icons.folder_shared, () => const Documentos()),
    _F('Paga y ahorro', Icons.savings, () => const Paga()),
  ],
  'Mi NAS': [
    _F('Copia de fotos y videos', Icons.backup, () => const CopiaFotos()),
    _F('Estado del NAS', Icons.monitor_heart, () => const EstadoNas()),
  ],
};

// Solo se muestran a la familia (el servidor también lo comprueba)
const _soloFamilia = {'Compra y citas familiares', 'Álbum familiar', 'Batería de la familia', 'Copia de fotos y videos', 'Estado del NAS'};

const _azul = Color(0xFF062A78);
const _img = 'assets/imagenes/';

// "Álbum familiar" -> mf_album_familiar.png
String _icono(String nombre) {
  var n = nombre.toLowerCase().replaceAll(' ', '_');
  const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ñ': 'n'};
  tildes.forEach((con, sin) => n = n.replaceAll(con, sin));
  return '${_img}mf_$n.png';
}

class Funciones extends StatefulWidget {
  const Funciones({super.key});
  @override
  State<Funciones> createState() => _Funciones();
}

class _Funciones extends State<Funciones> {
  final abiertos = <int>{0}; // "Mis cosas" empieza desplegado

  Widget _boton(BuildContext c, _F f) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => f.abrir == null
            ? aviso(c, '${f.nombre}: estará activa en una próxima versión')
            : Navigator.push(c, MaterialPageRoute(builder: (_) => f.abrir!())),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(children: [
            Image.asset(_icono(f.nombre), width: 58, height: 58),
            const SizedBox(height: 4),
            Text(f.nombre, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, height: 1.15, color: _azul)),
          ]),
        ),
      );

  // Un apartado: barra con la flechita y, al desplegar, el panel con sus iconos.
  // s = escala respecto a la imagen original (416 px de ancho)
  Widget _apartado(BuildContext context, int i, List<_F> funciones, double s) {
    final abierto = abiertos.contains(i);
    return Padding(
      padding: EdgeInsets.only(bottom: 7 * s),
      child: Column(children: [
        GestureDetector(
          onTap: () => setState(() => abierto ? abiertos.remove(i) : abiertos.add(i)),
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(abierto ? 0 : 10 * s)),
            child: Stack(children: [
              Image.asset('${_img}mf_barra$i.png', width: double.infinity, fit: BoxFit.fitWidth),
              Positioned(
                right: 6 * s,
                top: 0,
                bottom: 0,
                child: AnimatedRotation(
                  turns: abierto ? 0 : .5,
                  duration: const Duration(milliseconds: 250),
                  child: Icon(Icons.keyboard_arrow_up_rounded, size: 28 * s, color: _azul),
                ),
              ),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: !abierto
              ? const SizedBox(width: double.infinity)
              : Stack(children: [
                  Positioned.fill(child: Image.asset('${_img}mf_cuerpo$i.png', fit: BoxFit.fill)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    child: LayoutBuilder(
                      // El ancho completo, aunque el apartado tenga solo dos iconos
                      builder: (c, medidas) => SizedBox(
                        width: medidas.maxWidth,
                        child: Wrap(children: [
                          for (final f in funciones) SizedBox(width: medidas.maxWidth / 3, child: _boton(context, f)),
                        ]),
                      ),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final grupos = [for (final g in _grupos.values) g.where((f) => soyFamilia || !_soloFamilia.contains(f.nombre)).toList()];
    return Scaffold(
      backgroundColor: const Color(0xFF00B3F8),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, medidas) {
          final s = medidas.maxWidth / 436;
          return Column(children: [
            // La cabecera dibujada, con su botón de cerrar
            Stack(children: [
              Image.asset('${_img}mf_cabecera.png', width: medidas.maxWidth, fit: BoxFit.fitWidth),
              Positioned(
                right: 0,
                top: 0,
                width: 50 * s,
                height: 44 * s,
                child: Semantics(
                  button: true,
                  label: 'Cerrar',
                  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.pop(context)),
                ),
              ),
            ]),
            Expanded(
              child: ListView(padding: EdgeInsets.fromLTRB(10 * s, 8 * s, 10 * s, 4), children: [
                for (var i = 0; i < grupos.length; i++)
                  if (grupos[i].isNotEmpty) _apartado(context, i, grupos[i], s),
              ]),
            ),
          ]);
        }),
      ),
    );
  }
}
