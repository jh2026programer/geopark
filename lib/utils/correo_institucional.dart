/// Tipo de usuario según el dominio de su correo institucional. Solo sirve
/// para mostrarlo (estudiantes y docentes tienen los mismos permisos); el rol
/// (`estudiante`/`admin`/`super_admin`) se decide en la base de datos, nunca
/// por el correo.
enum TipoUsuario {
  estudiante('Estudiante'),
  docente('Docente');

  const TipoUsuario(this.etiqueta);

  final String etiqueta;
}

/// Correos institucionales aceptados por la app.
class CorreoInstitucional {
  CorreoInstitucional._();

  static const dominioEstudiantes = 'uts.edu.co';
  static const dominioDocentes = 'correo.uts.edu.co';

  static const mensajeError =
      'Usa tu correo institucional (@$dominioEstudiantes o @$dominioDocentes)';

  /// `null` si el correo no es institucional.
  static TipoUsuario? tipo(String email) {
    final correo = email.trim().toLowerCase();
    if (correo.endsWith('@$dominioDocentes')) return TipoUsuario.docente;
    if (correo.endsWith('@$dominioEstudiantes')) return TipoUsuario.estudiante;
    return null;
  }

  static bool esValido(String email) => tipo(email) != null;
}
