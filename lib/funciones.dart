// Centro de funciones: todo lo nuevo en una sola pantalla, ordenado por grupos.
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
import 'main.dart' show aviso;
import 'notas.dart';
import 'pizarra.dart';
import 'recuerdos.dart';

class _F {
  final String nombre;
  final IconData icono;
  final Widget Function()? abrir; // null = todavía no está
  const _F(this.nombre, this.icono, [this.abrir]);
}

final _grupos = <String, List<_F>>{
  'Mis cosas': [
    _F('Mis notas', Icons.note_alt, () => const Notas()),
    _F('Compra y calendario', Icons.shopping_cart, () => const Casa()),
    _F('Álbum familiar', Icons.photo_album, () => const Album()),
  ],
  'Familia y seguridad': [
    _F('Botón SOS', Icons.sos, () => const Sos()),
    _F('Ya llegué', Icons.where_to_vote, () => const YaLlegue()),
    _F('Batería del otro', Icons.battery_std, () => const Bateria()),
    _F('Horario semanal', Icons.calendar_view_week, () => const Horario()),
    _F('Recordatorios para el otro', Icons.notification_add, () => const Programar(recordatorio: true)),
  ],
  'Hacer juntos': [
    _F('Ver juntos', Icons.live_tv, () => const Juntos()),
    _F('Música a la vez', Icons.headphones, () => const Juntos(musica: true)),
    _F('Pizarra en directo', Icons.draw, () => const AyudaPizarra()),
    _F('Cuenta atrás', Icons.hourglass_bottom, () => const CuentaAtras()),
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

class Funciones extends StatelessWidget {
  const Funciones({super.key});

  Widget _boton(BuildContext c, _F f) => SizedBox(
        width: 100,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => f.abrir == null
              ? aviso(c, '${f.nombre}: estará activa en una próxima versión')
              : Navigator.push(c, MaterialPageRoute(builder: (_) => f.abrir!())),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Opacity(
              opacity: f.abrir == null ? .45 : 1,
              child: Column(children: [
                Icon(f.icono, size: 34, color: const Color(0xFF1565C0)),
                const SizedBox(height: 4),
                Text(f.nombre, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Más funciones')),
        body: SafeArea(
          child: ListView(children: [
            for (final g in _grupos.entries)
              ExpansionTile(
                title: Text(g.key, style: const TextStyle(fontWeight: FontWeight.bold)),
                initiallyExpanded: g.key == 'Mis cosas',
                children: [Wrap(children: [for (final f in g.value) _boton(context, f)])],
              ),
          ]),
        ),
      );
}
