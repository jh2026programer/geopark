import 'package:flutter/material.dart';
import '../theme/paleta.dart';

/// Gráfico de barras verticales simple (sin librerías): una barra por
/// valor, con su etiqueta debajo y el número encima de la más alta.
class GraficoBarras extends StatelessWidget {
  const GraficoBarras({
    super.key,
    required this.valores,
    required this.etiquetas,
    this.alto = 120,
    this.resaltar,
  });

  final List<int> valores;
  final List<String> etiquetas;
  final double alto;

  /// Índice de la barra destacada (p. ej. la hora pico).
  final int? resaltar;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final maximo = valores.fold<int>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: alto + 34,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < valores.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (valores[i] > 0 &&
                        (valores[i] == maximo || i == resaltar))
                      // Escala el número para que quepa en barras angostas
                      // (p. ej. 30 días).
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${valores[i]}',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: p.texto,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    const SizedBox(height: 2),
                    Container(
                      height: maximo == 0
                          ? 2
                          : (alto * valores[i] / maximo).clamp(2, alto),
                      decoration: BoxDecoration(
                        color: i == resaltar
                            ? p.primario
                            : p.primario.withOpacity(
                                valores[i] == 0 ? 0.15 : 0.55,
                              ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 14,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          etiquetas[i],
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(color: p.textoTenue, fontSize: 8.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fila "etiqueta ······ valor" con una barra horizontal proporcional.
class BarraHorizontal extends StatelessWidget {
  const BarraHorizontal({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.proporcion,
    this.color,
  });

  final String etiqueta;
  final String valor;

  /// Entre 0 y 1.
  final double proporcion;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final c = color ?? p.primario;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  etiqueta,
                  style: TextStyle(color: p.textoSecundario, fontSize: 12),
                ),
              ),
              Text(
                valor,
                style: TextStyle(
                  color: p.texto,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: proporcion.clamp(0, 1),
              minHeight: 6,
              color: c,
              backgroundColor: c.withOpacity(0.12),
            ),
          ),
        ],
      ),
    );
  }
}
