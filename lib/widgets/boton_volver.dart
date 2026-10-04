import 'package:flutter/material.dart';
import '../theme/paleta.dart';

/// Botón "← Volver" de la parte superior izquierda de las pantallas.
///
/// Un solo lugar para su tamaño: algo más grande que antes y con un área
/// táctil cómoda (mínimo 44 px de alto) sin mover el resto del diseño.
class BotonVolver extends StatelessWidget {
  const BotonVolver({
    super.key,
    this.texto = 'Volver',
    this.color,
    this.alPulsar,
  });

  final String texto;

  /// Por defecto, el color de acento del tema.
  final Color? color;

  /// Por defecto cierra la pantalla actual.
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.paleta.primarioClaro;
    return Semantics(
      button: true,
      label: texto,
      child: InkWell(
        onTap: alPulsar ?? () => Navigator.maybePop(context),
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back, color: color, size: 21),
                const SizedBox(width: 7),
                Text(
                  texto,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Variante cuadrada (solo la flecha) que usan las pantallas con cabecera de
/// color (QR, Reservar).
class BotonVolverCuadrado extends StatelessWidget {
  const BotonVolverCuadrado({super.key, this.alPulsar});

  /// Por defecto cierra la pantalla actual.
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Volver',
      child: GestureDetector(
        onTap: alPulsar ?? () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.paleta.texto.withOpacity(0.1),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(Icons.arrow_back, color: context.paleta.texto, size: 22),
        ),
      ),
    );
  }
}
