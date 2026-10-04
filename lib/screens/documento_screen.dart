import 'package:flutter/material.dart';
import '../config/documentos.dart';
import '../widgets/boton_volver.dart';
import '../theme/paleta.dart';

/// Muestra un documento de texto (guía de uso, términos, privacidad).
class DocumentoScreen extends StatelessWidget {
  const DocumentoScreen({super.key, required this.documento});

  final Documento documento;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.paleta.fondo,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: context.paleta.cabecera,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BotonVolver(color: context.paleta.textoAtenuado),
                    const SizedBox(height: 6),
                    Text(
                      documento.titulo,
                      style: TextStyle(
                        color: context.paleta.texto,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      documento.subtitulo,
                      style: TextStyle(
                        color: context.paleta.textoAtenuado,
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
                      color: context.paleta.aviso.withOpacity(0.1),
                      border: Border.all(
                        color: context.paleta.aviso.withOpacity(0.3),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      documento.aviso!,
                      style: TextStyle(
                        color: context.paleta.avisoTexto,
                        fontSize: 11,
                      ),
                    ),
                  ),
                for (final (i, s) in documento.secciones.indexed) ...[
                  if (i > 0) const SizedBox(height: 18),
                  Text(
                    s.titulo,
                    style: TextStyle(
                      color: context.paleta.texto,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.texto,
                    style: TextStyle(
                      color: context.paleta.textoClaro,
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
