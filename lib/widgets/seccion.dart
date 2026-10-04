import 'package:flutter/material.dart';
import '../theme/paleta.dart';

/// Tarjeta con título e ícono que agrupa opciones (Configuración, Ayuda).
class TarjetaSeccion extends StatelessWidget {
  const TarjetaSeccion({
    super.key,
    required this.icono,
    required this.titulo,
    required this.color,
    required this.children,
  });

  final IconData icono;
  final String titulo;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.paleta.superficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.texto.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 6),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icono, color: color, size: 15),
                ),
                const SizedBox(width: 10),
                Text(
                  titulo,
                  style: TextStyle(
                    color: context.paleta.texto,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          ...children,
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Fila de una sección: ícono, título, subtítulo y, si se puede tocar, una
/// flecha (o el widget [final]).
class ItemSeccion extends StatelessWidget {
  const ItemSeccion({
    super.key,
    required this.icono,
    required this.titulo,
    this.subtitulo,
    this.color,
    this.alPulsar,
    this.extremo,
  });

  final IconData icono;
  final String titulo;
  final String? subtitulo;

  /// Por defecto, el color de acento del tema.
  final Color? color;
  final VoidCallback? alPulsar;
  final Widget? extremo;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.paleta.primarioClaro;
    return InkWell(
      onTap: alPulsar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icono, color: color, size: 15),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      color: context.paleta.texto,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitulo != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitulo!,
                      style: TextStyle(
                        color: context.paleta.textoAtenuado,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (extremo != null)
              extremo!
            else if (alPulsar != null)
              Icon(
                Icons.chevron_right,
                color: context.paleta.deshabilitado,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}

/// Pregunta frecuente que se despliega al tocarla.
class PreguntaFrecuente extends StatelessWidget {
  const PreguntaFrecuente({
    super.key,
    required this.pregunta,
    required this.respuesta,
  });

  final String pregunta;
  final String respuesta;

  @override
  Widget build(BuildContext context) {
    return Theme(
      // Sin las líneas que ExpansionTile dibuja arriba y abajo.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        iconColor: context.paleta.primarioClaro,
        collapsedIconColor: context.paleta.primarioClaro,
        expandedAlignment: Alignment.centerLeft,
        title: Text(
          pregunta,
          style: TextStyle(
            color: context.paleta.texto,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        children: [
          Text(
            respuesta,
            style: TextStyle(
              color: context.paleta.textoSecundario,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
