import 'package:flutter_test/flutter_test.dart';
import 'package:mi_vida_universitaria/ui/study/card_sheet.dart';

void main() {
  test('pegar varias tarjetas: tab, barra, guion y dos puntos', () {
    final pairs = parseCardLines(
      'Capital del Perú\tLima\n'
      'Razón corriente | AC / PC\n'
      'α|Error tipo I\n'
      'VAN - Valor actual neto\n'
      'TIR: tasa que hace VAN = 0\n'
      '\n'
      'línea sin respuesta\n'
      ' | sin pregunta',
    );
    expect(pairs, [
      ('Capital del Perú', 'Lima'),
      ('Razón corriente', 'AC / PC'),
      ('α', 'Error tipo I'),
      ('VAN', 'Valor actual neto'),
      ('TIR', 'tasa que hace VAN = 0'),
    ]);
  });

  test('sin tab ni barra, corta en el primer guion o dos puntos', () {
    expect(parseCardLines('Error tipo I: rechazar H0 - alfa'), [
      ('Error tipo I', 'rechazar H0 - alfa'),
    ]);
    expect(parseCardLines('H0 - hipótesis nula: la del igual'), [
      ('H0', 'hipótesis nula: la del igual'),
    ]);
  });

  test('la barra gana a los dos puntos si la respuesta los tiene', () {
    expect(parseCardLines('Fórmula | IC: media ± z·σ/√n'), [
      ('Fórmula', 'IC: media ± z·σ/√n'),
    ]);
  });
}
