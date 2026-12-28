import 'package:flutter_test/flutter_test.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/note_calc.dart';

NoteLine text(String id, String value) => NoteLine(id: id, kind: LineKind.text, text: value);

Note note(List<NoteLine> lines) => Note(id: 'n1', name: lines.first.text, lines: lines, createdAt: 0);

void main() {
  group('computeNote', () {
    test('example note totals and balance', () {
      final n = note([
        text('0', 'October expenses'),
        text('1', 'Rent 450'),
        text('2', 'Groceries 82.50'),
        text('3', 'Gas 40 + 35'),
        text('4', 'Netflix 12'),
        text('5', 'Coffee 3.20 × 8'),
        text('6', 'Total'),
        text('7', 'Salary 1200 − Total'),
      ]);
      final calc = computeNote(n, {});
      expect(calc.values[1], 450);
      expect(calc.values[5], 25.6);
      expect(calc.values[6], 645.1);
      expect(calc.spent, 645.1);
      expect(calc.balance, 554.9);
    });

    test('currency per line and link price', () {
      final link = SavedLink(
        id: 'L1',
        url: 'https://tienda.example.com/x',
        normalizedUrl: 'https://tienda.example.com/x',
        title: 'Tienda',
        domain: 'tienda.example.com',
        price: 10,
        currency: r'$',
        tint: '#fff',
        createdAt: 0,
      );
      final n = Note(
        id: 'n1',
        name: 'Octubre',
        createdAt: 0,
        lines: [
          text('0', 'Octubre'),
          text('1', 'Café 3.20 EUR'),
          text('2', 'Pan 2'),
          NoteLine(id: '3', kind: LineKind.link, linkId: 'L1'),
          text('4', 'Total'),
        ],
      );
      final calc = computeNote(n, {'L1': link});
      expect(calc.values, [null, 3.2, 2, 10, 15.2]);
      expect(calc.currencies, [null, 'EUR', null, 'USD', null]);
      expect(calc.currency, 'EUR');
    });

    test('units multiply into Total', () {
      final calc = computeNote(
        note([
          text('0', 'Mercado'),
          text('1', 'Pollo 50lb a 4'),
          text('2', 'Arroz 3 kg a 2.5'),
          text('3', 'Total'),
        ]),
        {},
      );
      expect(calc.values, [null, 200, 7.5, 207.5]);
      expect(calc.spent, 207.5);
    });

    test('duplicate labels sum', () {
      final calc = computeNote(
        note([
          text('0', 'Gastos'),
          text('1', 'Gastos 5000'),
          text('2', 'Gastos 5000'),
          text('3', 'Total'),
        ]),
        {},
      );
      expect(calc.values, [null, 5000, 5000, 10000]);
      final calc2 = computeNote(
        note([
          text('0', 'Gastos'),
          text('1', '5000 de gastos'),
          text('2', '5000 de gastos'),
          text('3', 'Total'),
        ]),
        {},
      );
      expect(calc2.values, [null, 5000, 5000, 10000]);
    });

    test('leading number is the price, units keep quantities', () {
      final calc = computeNote(
        note([
          text('0', 'Mercado'),
          text('1', 'Arroz 100'),
          text('2', '200 arroz'),
          text('3', 'arroz 200 x 4'),
          text('4', 'arroz 200x4'),
          text('5', '3 kg arroz'),
          text('6', 'Total'),
        ]),
        {},
      );
      expect(calc.values, [null, 100, 200, 800, 800, null, 1900]);
      expect(calc.analyses[5]?.kind.name, 'quantity');
    });

    test('Total 1000 starts a balance and subtracts below', () {
      final calc = computeNote(
        note([
          text('0', 'Octubre'),
          text('1', 'Total 1000'),
          text('2', 'Pan 2'),
          text('3', 'Café 3.20'),
        ]),
        {},
      );
      expect(calc.values, [null, 994.8, 2, 3.2]);
      expect(calc.isTotal[1], true);
      expect(calc.spent, 994.8);
    });

    test('comments are ignored', () {
      final calc = computeNote(
        note([
          text('0', 'Octubre'),
          text('1', 'Pan 10'),
          text('2', '// anotación libre 999'),
          text('3', 'Café 5'),
          text('4', 'Total'),
        ]),
        {},
      );
      expect(calc.values[4], 15);
      expect(calc.spent, 15);
    });

    test('income is excluded from spent and feeds balance', () {
      final calc = computeNote(
        note([
          text('0', 'Octubre'),
          text('1', 'Pan 100'),
          text('2', '+ Sueldo 500'),
          text('3', 'Total'),
        ]),
        {},
      );
      expect(calc.spent, 100);
      expect(calc.income, 500);
      expect(calc.balance, 400);
      expect(calc.isIncome[2], true);
    });

    test('what-if is display-only', () {
      final calc = computeNote(
        note([
          text('0', 'Octubre'),
          text('1', 'Pan 100'),
          text('2', '? Cena 25'),
          text('3', 'Total'),
        ]),
        {},
      );
      expect(calc.values[2], 25);
      expect(calc.isWhatIf[2], true);
      expect(calc.spent, 100);
    });

    test('aggregate lines mirror totals', () {
      final calc = computeNote(
        note([
          text('0', 'Octubre'),
          text('1', 'Pan 100'),
          text('2', '+ Sueldo 500'),
          text('3', 'Total'),
          text('4', 'Total gastos'),
          text('5', 'Total ingresos'),
          text('6', 'Total balance'),
        ]),
        {},
      );
      expect(calc.values[4], calc.spent);
      expect(calc.values[5], calc.income);
      expect(calc.values[6], calc.balance);
    });

    test('sections hide members but keep their math', () {
      final lines = [
        text('0', 'Octubre'),
        text('1', 'Pan 10'),
        text('2', '# Compras'),
        text('3', 'Café 5'),
        NoteLine(id: '4', kind: LineKind.text, text: 'Leche 4'),
      ];
      lines[2].collapsed = true;
      final hidden = hiddenLineIds(lines);
      expect(hidden.contains('3'), true);
      expect(hidden.contains('4'), true);
      final calc = computeNote(Note(id: 'n', name: 'n', lines: lines, createdAt: 0), {});
      expect(calc.spent, 19);
    });
  });
}
