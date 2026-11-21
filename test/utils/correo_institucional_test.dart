// CP-01 y CP-02 del F-DC-125: dominios de correo aceptados en el registro.
import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/utils/correo_institucional.dart';

void main() {
  test(
    'CP-01 acepta estudiantes (@uts.edu.co) y docentes (@correo.uts.edu.co)',
    () {
      expect(
        CorreoInstitucional.tipo('ana@uts.edu.co'),
        TipoUsuario.estudiante,
      );
      expect(
        CorreoInstitucional.tipo(' Luis@Correo.UTS.edu.co '),
        TipoUsuario.docente,
      );
    },
  );

  test('CP-02 rechaza otros dominios, incluido @admin.uts.edu.co', () {
    for (final correo in [
      'ana@gmail.com',
      'ana@outlook.com',
      'ana@admin.uts.edu.co',
      'ana@uts.edu.co.com',
      'ana@xuts.edu.co',
    ]) {
      expect(CorreoInstitucional.esValido(correo), isFalse, reason: correo);
    }
  });
}
