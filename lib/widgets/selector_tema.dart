import 'package:flutter/material.dart';
import '../theme/paleta.dart';
import '../theme/tema.dart';

/// Claro / Oscuro / Según el celular. Cambia el tema al instante y lo
/// recuerda en este celular.
class SelectorTema extends StatelessWidget {
  const SelectorTema({super.key});

  static const _opciones = [
    (ThemeMode.light, Icons.light_mode_outlined, 'Claro'),
    (ThemeMode.dark, Icons.dark_mode_outlined, 'Oscuro'),
    (ThemeMode.system, Icons.phone_android, 'Celular'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaApp.modo,
      builder: (context, modo, _) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
        child: Row(
          children: [
            for (final (valor, icono, texto) in _opciones) ...[
              if (valor != ThemeMode.light) const SizedBox(width: 8),
              Expanded(
                child: _Opcion(
                  icono: icono,
                  texto: texto,
                  elegida: modo == valor,
                  paleta: p,
                  alPulsar: () => TemaApp.cambiar(valor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.icono,
    required this.texto,
    required this.elegida,
    required this.paleta,
    required this.alPulsar,
  });

  final IconData icono;
  final String texto;
  final bool elegida;
  final Paleta paleta;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final color = elegida ? paleta.primario : paleta.textoSecundario;
    return Semantics(
      button: true,
      selected: elegida,
      label: 'Tema $texto',
      child: InkWell(
        onTap: alPulsar,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: elegida
                ? paleta.primario.withOpacity(0.12)
                : paleta.superficieAlta,
            border: Border.all(
              color: elegida ? paleta.primario : paleta.borde,
              width: elegida ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(icono, color: color, size: 20),
              const SizedBox(height: 4),
              Text(
                texto,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: elegida ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja inferior con el selector de tema (para el panel de administración,
/// que no tiene pantalla de Configuración).
Future<void> mostrarSelectorTema(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text(
                'Apariencia',
                style: TextStyle(
                  color: context.paleta.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SelectorTema(),
          ],
        ),
      ),
    ),
  );
}
