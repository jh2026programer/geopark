import 'package:flutter/material.dart';
import '../config/documentos.dart';
import '../widgets/boton_volver.dart';

/// Muestra un documento de texto (guía de uso, términos, privacidad).
class DocumentoScreen extends StatelessWidget {
  const DocumentoScreen({super.key, required this.documento});

  final Documento documento;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFF0D1B3E),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BotonVolver(color: Color(0xFF4A7FA5)),
                    const SizedBox(height: 6),
                    Text(
                      documento.titulo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      documento.subtitulo,
                      style: const TextStyle(
                        color: Color(0xFF6B8FB5),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              children: [
                if (documento.aviso != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withOpacity(0.1),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withOpacity(0.3),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      documento.aviso!,
                      style: const TextStyle(
                        color: Color(0xFFFCD34D),
                        fontSize: 11,
                      ),
                    ),
                  ),
                for (final (i, s) in documento.secciones.indexed) ...[
                  if (i > 0) const SizedBox(height: 18),
                  Text(
                    s.titulo,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.texto,
                    style: const TextStyle(
                      color: Color(0xFFB8CCE0),
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
