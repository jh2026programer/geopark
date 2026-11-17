import 'app_info.dart';

/// Un documento de texto de la app (guía, términos, privacidad).
class Documento {
  const Documento({
    required this.titulo,
    required this.subtitulo,
    required this.secciones,
    this.aviso,
  });

  final String titulo;
  final String subtitulo;
  final List<SeccionDocumento> secciones;

  /// Nota destacada al comienzo (p. ej. "borrador").
  final String? aviso;
}

class SeccionDocumento {
  const SeccionDocumento(this.titulo, this.texto);

  final String titulo;
  final String texto;
}

/// Contenidos de Ayuda y Configuración. Describen la app tal como funciona;
/// si cambia una regla (p. ej. la duración de la reserva), revisar aquí.
class Documentos {
  Documentos._();

  static const _borrador =
      'Borrador preliminar del proyecto académico GeoPark. El equipo y la '
      'institución deben revisarlo antes de publicar la app.';

  /// Guía de uso. [minutos] es la duración vigente de la reserva.
  static Documento guia(int minutos) => Documento(
    titulo: 'Guía de uso',
    subtitulo: 'Cómo reservar y usar el parqueadero con GeoPark',
    secciones: [
      const SeccionDocumento(
        '1. Antes de reservar',
        'Activa la ubicación del celular con la opción "Usar ubicación '
            'precisa". GeoPark la necesita para calcular cuánto tardas en '
            'llegar al parqueadero.',
      ),
      SeccionDocumento(
        '2. Reservar un espacio',
        'En la pestaña Reservar, la app calcula tu tiempo de llegada a la '
            'entrada del parqueadero teniendo en cuenta el tráfico. Si llegas '
            'en $minutos minutos o menos, puedes elegir un espacio de la lista '
            '(filtra por sótano o busca por número) y confirmar. Si tardas '
            'más, la app no te deja reservar: vuelve a intentarlo cuando '
            'estés más cerca.',
      ),
      SeccionDocumento(
        '3. Llegar a tiempo',
        'Desde que reservas tienes $minutos minutos para validar tu código QR '
            'en la entrada. Con "Ver ruta al parqueadero" (en la pestaña QR) '
            'la app te guía por las calles, te dice cuánto te falta y te avisa '
            'si vas justo o si ya no alcanzas.',
      ),
      const SeccionDocumento(
        '4. Entrar',
        'Muestra tu código QR al personal de la entrada. Al escanearlo queda '
            'registrada tu entrada y el espacio pasa a "ocupado".',
      ),
      const SeccionDocumento(
        '5. Salir',
        'Al salir, muestra de nuevo el mismo código QR. Al escanearlo queda '
            'registrada tu salida y el espacio vuelve a estar disponible.',
      ),
      const SeccionDocumento(
        'Si no vas a llegar',
        'Cancela la reserva desde la pestaña QR para que otra persona pueda '
            'usar el espacio. Si no la cancelas y no llegas a tiempo, la '
            'reserva vence sola y queda en tu historial como "vencida".',
      ),
    ],
  );

  static const terminos = Documento(
    titulo: 'Términos y condiciones',
    subtitulo: 'Condiciones de uso de GeoPark',
    aviso: _borrador,
    secciones: [
      SeccionDocumento(
        'Quién puede usar GeoPark',
        'Estudiantes (correo @uts.edu.co) y docentes (correo '
            '@correo.uts.edu.co) de la ${AppInfo.institucion}. Las cuentas del '
            'personal de administración las crea la administración de la app.',
      ),
      SeccionDocumento(
        'La reserva',
        'Cada cuenta puede tener una sola reserva activa a la vez. La reserva '
            'es personal: el código QR solo es válido para la moto registrada '
            'en la cuenta que la hizo. Para reservar debes tener la ubicación '
            'activa y poder llegar dentro del tiempo de la reserva.',
      ),
      SeccionDocumento(
        'Plazo',
        'Si no validas el QR en la entrada antes de que venza la reserva, el '
            'espacio se libera automáticamente para otros usuarios.',
      ),
      SeccionDocumento(
        'Datos verídicos',
        'Debes registrar tu nombre real y la placa de la motocicleta que vas a '
            'usar, y mantenerlos actualizados desde tu perfil.',
      ),
      SeccionDocumento(
        'Suspensión de cuentas',
        'La administración puede suspender una cuenta por mal uso (por '
            'ejemplo, reservas que se dejan vencer de forma repetida). La '
            'suspensión indica el motivo y la duración; mientras dura, la '
            'persona puede entrar a la app pero no reservar.',
      ),
      SeccionDocumento(
        'Alcance del servicio',
        'GeoPark gestiona la reserva de espacios. El uso del parqueadero se '
            'rige por el reglamento de la institución.',
      ),
    ],
  );

  static const privacidad = Documento(
    titulo: 'Política de privacidad',
    subtitulo: 'Qué datos usa GeoPark y para qué',
    aviso: _borrador,
    secciones: [
      SeccionDocumento(
        'Datos de tu cuenta',
        'Nombres, apellidos, correo institucional, placa, marca y color de la '
            'moto, tipo de cuenta, fecha de registro, último acceso y fecha en '
            'que aceptaste esta política. Se usan para '
            'identificarte en la entrada del parqueadero y administrar las '
            'reservas.',
      ),
      SeccionDocumento(
        'Tus reservas',
        'Espacio, fecha y hora, estado (activa, en curso, completada, '
            'cancelada o vencida), horas de entrada y salida, y la distancia '
            'y el tiempo de llegada estimados al momento de reservar.',
      ),
      SeccionDocumento(
        'Tu ubicación',
        'Se usa en tu celular para calcular si alcanzas a llegar y para '
            'guiarte en el mapa. Para calcular la ruta con tráfico, tus '
            'coordenadas se envían al servicio de mapas TomTom en ese momento. '
            'GeoPark no guarda tu recorrido: en la reserva solo queda la '
            'distancia y el tiempo estimados. El seguimiento en vivo funciona '
            'solo mientras tienes abierto el mapa "Ruta al parqueadero".',
      ),
      SeccionDocumento(
        'Quién ve tus datos',
        'El personal de administración ve tu nombre, datos de la moto y reservas para '
            'validar la entrada y la salida. La administración general de la '
            'app ve además las cuentas y el historial de acciones '
            'administrativas. Los datos se guardan en Firebase (Google).',
      ),
      SeccionDocumento(
        'Tus derechos',
        'Puedes actualizar tus datos desde tu perfil. El tratamiento de datos '
            'personales en Colombia se rige por la Ley 1581 de 2012 y por la '
            'política de datos de la institución.',
      ),
    ],
  );

  /// Preguntas frecuentes de Ayuda. [minutos] es la duración vigente.
  static List<(String, String)> preguntas(int minutos) => [
    (
      '¿Cómo reservo un espacio?',
      'Entra a Reservar con la ubicación activa. Si alcanzas a llegar a '
          'tiempo, elige un espacio disponible de la lista y confírmalo. Tu '
          'código QR aparece en la pestaña QR.',
    ),
    (
      '¿Cuánto tiempo tengo para llegar?',
      '$minutos minutos desde que reservas. En ese tiempo debes validar tu '
          'código QR en la entrada del parqueadero.',
    ),
    (
      '¿Por qué no me deja reservar?',
      'Puede ser porque: el parqueadero está cerrado (fuera del horario); '
          'tienes la ubicación apagada o en modo aproximado; tu '
          'tiempo de llegada es mayor a $minutos minutos; ya tienes una '
          'reserva activa; tu cuenta está suspendida; o no hay espacios '
          'disponibles.',
    ),
    (
      '¿Cómo se calcula mi tiempo de llegada?',
      'Con tu ubicación y la ruta por calles de TomTom, que tiene en cuenta '
          'el tráfico. Si TomTom no responde, se estima con la distancia en '
          'línea recta a 25 km/h. Si estás a 300 m o menos de la entrada, '
          'siempre puedes reservar.',
    ),
    (
      '¿Qué pasa si no llego a tiempo?',
      'La reserva vence, el espacio se libera para otros y queda en tu '
          'historial como "vencida". Si sabes que no vas a llegar, cancélala '
          'desde la pestaña QR.',
    ),
    (
      '¿Cómo uso el código QR?',
      'Muéstralo al personal al entrar (registra tu entrada) y otra vez al '
          'salir (registra tu salida y libera el espacio).',
    ),
    (
      '¿Puedo tener varias reservas activas?',
      'No. Cada cuenta puede tener una sola reserva activa o en curso, aunque '
          'uses la app en varios celulares.',
    ),
    (
      '¿Qué significa "Fuera de servicio"?',
      'Es un espacio que la administración inhabilitó (por ejemplo, por '
          'daños). No se puede reservar hasta que lo habiliten de nuevo.',
    ),
    (
      'Mi cuenta aparece suspendida, ¿qué hago?',
      'En tu perfil verás el motivo y hasta cuándo dura. Si crees que es un '
          'error, comunícate con la administración del parqueadero.',
    ),
    (
      '¿Cómo cambio mi placa o mi nombre?',
      'En Perfil → Editar. Escribe la placa tal como aparece en tu moto, '
          'con o sin guion (por ejemplo ABC-12D).',
    ),
    (
      'Olvidé mi contraseña',
      'En la pantalla de inicio de sesión toca "¿Olvidaste tu contraseña?" y '
          'te llegará un enlace a tu correo institucional. Revisa también la '
          'carpeta de correo no deseado.',
    ),
  ];
}
