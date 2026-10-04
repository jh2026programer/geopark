import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/utils/nombres.dart';
import 'package:geopark/utils/placa.dart';

void main() {
  group('NombrePersona', () {
    test('normaliza espacios y mayúsculas', () {
      expect(NombrePersona.normalizar('  jhon   emerson '), 'Jhon Emerson');
      expect(NombrePersona.normalizar('DE LA HOZ ruiz'), 'De la Hoz Ruiz');
      expect(NombrePersona.normalizar("o'neil"), "O'Neil");
      expect(NombrePersona.normalizar('   '), '');
    });

    test('nombre corto: primer nombre + primer apellido', () {
      expect(
        NombrePersona.corto('Jhon Emerson', 'Blanco Pineda'),
        'Jhon Blanco',
      );
      expect(NombrePersona.corto('Ana', 'Ruiz'), 'Ana Ruiz');
      expect(
        NombrePersona.corto('María de los Ángeles', 'Gómez'),
        'María Gómez',
      );
      expect(NombrePersona.corto('Luis', 'de la Hoz Pérez'), 'Luis De la Hoz');
      expect(NombrePersona.corto('Pedro', ''), 'Pedro');
    });

    test('nombre corto desde el nombre completo (cuentas viejas)', () {
      expect(
        NombrePersona.cortoDesdeCompleto('Jhon Emerson Blanco Pineda'),
        'Jhon Blanco',
      );
      expect(
        NombrePersona.cortoDesdeCompleto('Juan Pérez Gómez'),
        'Juan Pérez',
      );
      expect(NombrePersona.cortoDesdeCompleto('Ana Ruiz'), 'Ana Ruiz');
      expect(NombrePersona.cortoDesdeCompleto('Ana'), 'Ana');
      expect(NombrePersona.cortoDesdeCompleto(''), '');
    });

    test('validación', () {
      expect(NombrePersona.validar('Jhon Emerson', 'nombres'), isNull);
      expect(NombrePersona.validar('Ñuñez Úrsula', 'apellidos'), isNull);
      expect(NombrePersona.validar('', 'nombres'), isNotNull);
      expect(NombrePersona.validar('J', 'nombres'), isNotNull);
      expect(NombrePersona.validar('Jhon2', 'nombres'), isNotNull);
      expect(NombrePersona.validar('de la', 'apellidos'), isNotNull);
      expect(NombrePersona.validar('a' * 61, 'nombres'), isNotNull);
    });
  });

  group('PlacaMoto', () {
    test('acepta el formato con y sin guion, en cualquier caja', () {
      for (final placa in [
        'JHD65W',
        'JHD-65W',
        'jhd65w',
        'jhd-65w',
        'JHD 65W',
      ]) {
        expect(PlacaMoto.esValida(placa), isTrue, reason: placa);
        expect(PlacaMoto.normalizar(placa), 'JHD65W');
      }
    });

    test('rechaza otros formatos', () {
      for (final placa in [
        'ABC123',
        'AB12C',
        'ABC12',
        'ABC-123',
        '123ABC',
        'ABCD5W',
        '',
      ]) {
        expect(PlacaMoto.esValida(placa), isFalse, reason: placa);
      }
      expect(PlacaMoto.validar(''), isNotNull);
      expect(PlacaMoto.validar('ABC12D'), isNull);
    });
  });
}
