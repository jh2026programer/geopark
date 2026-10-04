/// Reglas para los nombres y apellidos de las personas.
///
/// En el registro se piden por separado; en la app se saluda con el nombre
/// corto (primer nombre + primer apellido), p. ej. "Jhon Blanco".
class NombrePersona {
  NombrePersona._();

  /// Letras (con tildes, ñ, ü), espacios, apóstrofo y guion. Sin números ni
  /// otros símbolos.
  static final _permitido = RegExp(r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ' -]+$");

  /// Partículas que no son un nombre ni un apellido por sí solas
  /// ("María de los Ángeles", "de la Hoz").
  static const _particulas = {'de', 'del', 'la', 'las', 'los', 'y', 'san'};

  static const minimo = 2;
  static const maximo = 60;

  /// Quita espacios sobrantes y pone mayúscula inicial en cada palabra
  /// (las partículas quedan en minúscula, salvo al comienzo):
  /// "  jhon   emerson " -> "Jhon Emerson", "DE LA HOZ" -> "De la Hoz".
  static String normalizar(String texto) {
    final palabras = texto.trim().split(RegExp(r'\s+'));
    if (palabras.length == 1 && palabras.first.isEmpty) return '';
    return [
      for (var i = 0; i < palabras.length; i++)
        _capitalizar(palabras[i], esPrimera: i == 0),
    ].join(' ');
  }

  static String _capitalizar(String palabra, {required bool esPrimera}) {
    final minuscula = palabra.toLowerCase();
    if (!esPrimera && _particulas.contains(minuscula)) return minuscula;
    // Respeta los compuestos con guion o apóstrofo: "o'neil" -> "O'Neil".
    return minuscula.splitMapJoin(
      RegExp(r"[-']"),
      onNonMatch: (parte) =>
          parte.isEmpty ? parte : parte[0].toUpperCase() + parte.substring(1),
    );
  }

  /// Mensaje de error, o `null` si [texto] es válido. [campo] es "nombres" o
  /// "apellidos".
  static String? validar(String texto, String campo) {
    final limpio = normalizar(texto);
    if (limpio.isEmpty) return 'Escribe tus $campo';
    if (limpio.length < minimo) return 'Tus $campo son muy cortos';
    if (limpio.length > maximo) return 'Tus $campo son muy largos';
    if (!_permitido.hasMatch(limpio)) {
      return 'Tus $campo solo pueden tener letras';
    }
    if (!limpio.split(' ').any((p) => !_particulas.contains(p.toLowerCase()))) {
      return 'Revisa tus $campo';
    }
    return null;
  }

  /// "Juan Carlos" + "Pérez Gómez" -> "Juan Pérez";
  /// "Ana" + "de la Hoz Ruiz" -> "Ana De la Hoz".
  static String corto(String nombres, String apellidos) {
    final nombre = _primero(nombres);
    final apellido = _primero(apellidos);
    return [nombre, apellido].where((p) => p.isNotEmpty).join(' ');
  }

  /// Para cuentas que solo tienen el nombre completo (registradas antes de
  /// separar nombres y apellidos, o personal creado por el super_admin):
  /// 1-2 palabras se dejan igual; con 3 se toman las dos primeras (lo más
  /// común es un nombre y dos apellidos); con 4 o más, la primera y la
  /// tercera (dos nombres y dos apellidos).
  static String cortoDesdeCompleto(String completo) {
    final palabras = normalizar(
      completo,
    ).split(' ').where((p) => p.isNotEmpty).toList();
    if (palabras.length <= 2) return palabras.join(' ');
    if (palabras.length == 3) return '${palabras[0]} ${palabras[1]}';
    return '${palabras[0]} ${palabras[2]}';
  }

  /// Separa un nombre completo en (nombres, apellidos) para precargar el
  /// formulario de las cuentas viejas: con 4 o más palabras, las dos últimas
  /// son apellidos; con 2 o 3, las últimas dos o una. El usuario lo revisa
  /// antes de guardar.
  static (String, String) separar(String completo) {
    final palabras = normalizar(
      completo,
    ).split(' ').where((p) => p.isNotEmpty).toList();
    if (palabras.isEmpty) return ('', '');
    if (palabras.length == 1) return (palabras.first, '');
    final corte = palabras.length >= 4
        ? palabras.length - 2
        : palabras.length == 3
        ? 1
        : 1;
    return (
      palabras.sublist(0, corte).join(' '),
      palabras.sublist(corte).join(' '),
    );
  }

  /// Primera palabra, incluidas las partículas que la preceden
  /// ("de la Hoz Ruiz" -> "De la Hoz").
  static String _primero(String texto) {
    final palabras = normalizar(
      texto,
    ).split(' ').where((p) => p.isNotEmpty).toList();
    final resultado = <String>[];
    for (final palabra in palabras) {
      resultado.add(palabra);
      if (!_particulas.contains(palabra.toLowerCase())) break;
    }
    return resultado.join(' ');
  }
}
