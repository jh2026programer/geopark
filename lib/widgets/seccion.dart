import 'package:flutter/material.dart';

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
        color: const Color(0xFF1A1A2A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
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
                  style: const TextStyle(
                    color: Colors.white,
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
    this.color = const Color(0xFF5B9BD5),
    this.alPulsar,
    this.extremo,
  });

  final IconData icono;
  final String titulo;
  final String? subtitulo;
  final Color color;
  final VoidCallback? alPulsar;
  final Widget? extremo;

  @override
  Widget build(BuildContext context) {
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitulo != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitulo!,
                      style: const TextStyle(
                        color: Color(0xFF6B8FB5),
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
              const Icon(
                Icons.chevron_right,
                color: Color(0xFF3A3A50),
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
        iconColor: const Color(0xFF5B9BD5),
        collapsedIconColor: const Color(0xFF5B9BD5),
        expandedAlignment: Alignment.centerLeft,
        title: Text(
          pregunta,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        children: [
          Text(
            respuesta,
            style: const TextStyle(
              color: Color(0xFF9AB8D4),
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
