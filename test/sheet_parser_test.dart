import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/sheet_parser.dart';

List<String> texts(SheetScan s) => s.items.map((i) => i.text).toList();
List<double> amounts(SheetScan s) => [for (final i in s.items) if (i.amount != null) i.amount!];

void main() {
  setUp(CalcSettings.reset);

  test('handwritten list with a heading', () {
    final scan = parseExpenseSheet([
      'Gastos semana',
      'almuerzo 12.500',
      'uber 8 mil',
      'mercado 45.300',
      'farmacia 23,50',
      'sueldo 1.200.000',
      'Total 89.323,50',
    ]);
    expect(scan.title, 'Gastos semana');
    expect(amounts(scan), [12500, 8000, 45300, 23.5, 1200000]);
    expect(scan.items.last.income, isTrue);
    expect(scan.writtenTotal, 89323.5);
    expect(texts(scan).first, 'Almuerzo 12.500');
  });

  for (final degrees in [0, 12, -12, 90, 180, 270]) {
    test('two columns on a photo turned $degrees degrees', () {
      final a = degrees * math.pi / 180;
      math.Point<num> turn(num x, num y) =>
          math.Point(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a));
      TiltedLine line(String text, num l, num t, num r, num b) =>
          (text: text, corners: [turn(l, t), turn(r, t), turn(r, b), turn(l, b)]);
      final rows = groupOcrRows(straightenLines([
        line('8.000', 700, 100, 800, 130),
        line('3.500', 700, 180, 800, 210),
        line('Taxi', 10, 100, 90, 130),
        line('Pan', 10, 180, 70, 210),
      ]));
      expect(rows, ['Taxi 8.000', 'Pan 3.500']);
    });
  }

  test('two columns joined into rows', () {
    final rows = groupOcrRows(const [
      OcrLine('Taxi', 10, 100, 60, 120),
      OcrLine('8.000', 200, 102, 260, 121),
      OcrLine('Cine 2x10', 10, 140, 90, 160),
      OcrLine('Pan', 10, 180, 40, 200),
      OcrLine('3.500', 200, 181, 250, 199),
    ]);
    expect(rows, ['Taxi 8.000', 'Cine 2x10', 'Pan 3.500']);
    final scan = parseExpenseSheet(rows);
    expect(amounts(scan), [8000, 20, 3500]);
  });

  test('amount on the next row and OCR slips', () {
    final scan = parseExpenseSheet(['Arriendo', '1.2OO.OOO', 'Luz ....... 85.5OO-', 'Internet l20.000']);
    expect(amounts(scan), [1200000, 85500, 120000]);
    expect(texts(scan).first, 'Arriendo 1200000');
  });

  test('printed receipt keeps items and skips payment rows', () {
    final scan = parseExpenseSheet([
      'EXITO',
      'NIT 890.900.608-9',
      'LECHE 4.500',
      '2 ARROZ 3.200',
      'SUBTOTAL 7.700',
      'IVA 0',
      'TOTAL A PAGAR \$7.700',
      'EFECTIVO \$10.000',
      'CAMBIO \$2.300',
    ]);
    expect(amounts(scan), [4500, 3200]);
    expect(scan.writtenTotal, 7700);
    expect(scan.itemsSum, 7700);
  });

  test('receipt without readable items keeps the total', () {
    final scan = parseExpenseSheet(['TIENDAS D1', 'Calle 10', 'TOTAL', '\$ 45.900', 'GRACIAS']);
    expect(amounts(scan), [45900]);
  });

  test('handwritten card payment is an expense', () {
    final scan = parseExpenseSheet(['tarjeta de crédito 200.000', 'gasolina 50 mil']);
    expect(amounts(scan), [200000, 50000]);
  });

  test('amounts before the words and a total that does not add up', () {
    final scan = parseExpenseSheet(['5o0 pan', '600 agua', '700 arroz', '8ou platano', '650 carne', '280 insumos', 'total:5800']);
    expect(amounts(scan), [500, 600, 700, 800, 650, 280]);
    expect(scan.writtenTotal, 5800);
  });

  test('cleanOcrRow', () {
    expect(cleanOcrRow('Luz ....... 85.5OO-'), 'Luz 85.500');
    expect(cleanOcrRow('Internet l20.000'), 'Internet 120.000');
    expect(cleanOcrRow('almuerz0 12.500'), 'almuerzo 12.500');
    expect(cleanOcrRow('ARR0Z 800'), 'ARROZ 800');
    expect(cleanOcrRow('ARRO2 800'), 'ARROZ 800');
    expect(cleanOcrRow('5ou pan'), '500 pan');
    expect(cleanOcrRow('Total IO00'), 'Total 1000');
  });

  test('a handwritten note without amounts is copied whole', () {
    final scan = parseExpenseSheet([
      'Lista del mercado',
      'comprar pan',
      '3 huevos',
      'leche 4.500',
      'llamar a mamá',
    ]);
    expect(scan.title, 'Lista del mercado');
    expect(texts(scan), ['Comprar pan', '3 huevos', 'Leche 4.500', 'Llamar a mamá']);
    expect(scan.items.map((i) => i.amount), [null, 3, 4500, null]);
  });
}
