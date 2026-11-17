import 'package:flutter_test/flutter_test.dart';
import 'package:geopark/utils/moto.dart';

void main() {
  group('marca', () {
    test('acepta marcas comunes', () {
      for (final marca in [
        'Yamaha',
        'AKT',
        'Hero',
        'TVS',
        'Royal Enfield',
        'KTM',
      ]) {
        expect(DatosMoto.validarMarca(marca), isNull, reason: marca);
      }
    });

    test('rechaza vacía, muy corta o con símbolos', () {
      expect(DatosMoto.validarMarca('   '), isNotNull);
      expect(DatosMoto.validarMarca('Y'), isNotNull);
      expect(DatosMoto.validarMarca('Yam@ha'), isNotNull);
    });
  });

  group('color', () {
    test('acepta colores con tildes y varias palabras', () {
      for (final color in ['Negro', 'azul oscuro', 'Café']) {
        expect(DatosMoto.validarColor(color), isNull, reason: color);
      }
    });

    test('rechaza vacío, muy corto o con números', () {
      expect(DatosMoto.validarColor(''), isNotNull);
      expect(DatosMoto.validarColor('Az'), isNotNull);
      expect(DatosMoto.validarColor('Negro2'), isNotNull);
    });
  });

  test('normaliza espacios y primera letra', () {
    expect(DatosMoto.normalizar('  royal   enfield '), 'Royal enfield');
    expect(DatosMoto.normalizar('AKT'), 'AKT');
  });

  test('texto para mostrar', () {
    expect(DatosMoto.texto('Yamaha', 'Negro'), 'Yamaha · Negro');
    expect(DatosMoto.texto('Yamaha', ''), 'Yamaha');
    expect(DatosMoto.texto('', ''), '');
  });
}
