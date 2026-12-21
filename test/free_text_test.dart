import 'package:flutter_test/flutter_test.dart';
import 'package:notelink/core/amounts.dart';
import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/categories.dart';
import 'package:notelink/core/currency.dart';
import 'package:notelink/core/evaluator.dart';
import 'package:notelink/core/line_dates.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/note_calc.dart';
import 'package:notelink/core/text_numbers.dart';

double? money(String text) {
  final a = analyzeLine(text, EvalContext());
  return a.kind == AmountKind.money ? a.value : null;
}

void main() {
  setUp(CalcSettings.reset);

  group('localized numbers', () {
    test('comma decimals and dot thousands', () {
      expect(money('Almuerzo 12,50'), 12.5);
      expect(money('café 3,5'), 3.5);
      expect(money('Renta 1.200'), 1200);
      expect(money('Almuerzo \$12.000'), 12000);
      expect(money('pagué 1.250,75 de luz'), 1250.75);
      expect(money('super 45.300'), 45300);
      expect(money('carro 1.200.000'), 1200000);
      expect(money('Salary 1,200'), 1200);
      expect(money('Rent 1,234.56'), 1234.56);
      expect(money('almuerzo 12.50'), 12.5);
      expect(money('gasolina 0.750'), 0.75);
    });

    test('normalization keeps plain text', () {
      expect(normalizeNumberText('Coffee 3.20 × 8'), 'Coffee 3.20 × 8');
      expect(normalizeNumberText('2..5 + 1'), '2..5 + 1');
    });
  });

  group('spoken amounts', () {
    test('multipliers', () {
      expect(money('peluquería 10 mil'), 10000);
      expect(money('mercado 20 lucas'), 20000);
      expect(money('moto 2 palos'), 2000000);
      expect(money('carro 1,5 millones'), 1500000);
      expect(money('mercado 1.5k'), 1500);
      expect(money('arriendo 1m'), 1000000);
    });

    test('number words', () {
      expect(money('gasté veinte en gasolina'), 20);
      expect(money('almuerzo doscientos cincuenta'), 250);
      expect(money('taxi treinta y cinco mil'), 35000);
      expect(money('mercado mil quinientos'), 1500);
      expect(money('lunch twenty five'), 25);
      expect(money('un café 3'), 3);
    });
  });

  group('natural connectors', () {
    test('operators in words', () {
      expect(money('cine 2x10'), 20);
      expect(money('cena con Ana 60 entre 3'), 20);
      expect(money('pizza 90 dividido entre 3'), 30);
      expect(money('compré pan 2 y leche 3'), 5);
      expect(money('pan 2, leche 3'), 5);
      expect(money('gimnasio 30 x mes'), 30);
      expect(money('Netflix 15 mensual'), 15);
      expect(money('internet 30 (mitad)'), 15);
      expect(money('la mitad de 80 en gasolina'), 40);
    });

    test('ranges still work', () {
      final r = analyzeLine('zapatos de 50 a 70', EvalContext());
      expect(r.kind, AmountKind.range);
    });
  });

  group('units only next to numbers', () {
    test('everyday words are not units', () {
      expect(analyzeLine('pie de manzana 5', EvalContext()).unit, isNull);
      expect(money('pie de manzana 5'), 5);
      expect(analyzeLine('arriendo 1m', EvalContext()).unit, isNull);
      expect(money('3 kilos de papa a 2'), 6);
      expect(money('tela 2m a 5'), 10);
    });
  });

  group('leading number', () {
    test('service words are money, goods are quantities', () {
      expect(money('25 taxi'), 25);
      expect(money('40 gasolina'), 40);
      expect(analyzeLine('50 pan', EvalContext()).kind, AmountKind.quantity);
      expect(analyzeLine('3 empanadas', EvalContext()).kind, AmountKind.quantity);
    });
  });

  group('income words', () {
    test('marks income without plus', () {
      expect(isIncomeLine('sueldo 2000'), isTrue);
      expect(isIncomeLine('me pagaron 500'), isTrue);
      expect(isIncomeLine('venta bici 80'), isTrue);
      expect(isIncomeLine('Salary 1200 − Total'), isFalse);
      expect(isIncomeLine('almuerzo 12'), isFalse);
      expect(isIncomeLine('- reembolso 20'), isFalse);
      expect(isIncomeLine('sueldo'), isFalse);
    });

    test('income lines feed the balance', () {
      final note = Note(id: 'n', name: 'Mes', createdAt: 0, lines: [
        NoteLine(id: '0', kind: LineKind.text, text: 'Mes'),
        NoteLine(id: '1', kind: LineKind.text, text: 'sueldo 2.000'),
        NoteLine(id: '2', kind: LineKind.text, text: 'almuerzo 12,50'),
        NoteLine(id: '3', kind: LineKind.text, text: 'taxi 7,50'),
      ]);
      final calc = computeNote(note, {});
      expect(calc.income, 2000);
      expect(calc.spent, 20);
      expect(calc.balance, 1980);
    });
  });

  group('dates in lines', () {
    final now = DateTime(2026, 12, 20);
    test('relative and written dates', () {
      expect(findLineDate('ayer comida 15', now: now)?.date, DateTime(2026, 12, 19));
      expect(findLineDate('15 de mayo farmacia 30', now: now)?.date, DateTime(2026, 5, 15));
      expect(findLineDate('15/05 farmacia 30', now: now)?.date, DateTime(2026, 5, 15));
      expect(findLineDate('gasolina 40 el lunes', now: now)?.date, DateTime(2026, 12, 14));
      expect(findLineDate('pizza 12/3', now: now), isNull);
    });

    test('dates do not change the amount', () {
      expect(money('15 de mayo farmacia 30'), 30);
      expect(money('15/05 farmacia 30'), 30);
      expect(money('ayer comida 15'), 15);
      expect(money('pizza 12/3'), 4);
    });
  });

  group('currency', () {
    test('user currency and dollar sign', () {
      CalcSettings.defaultCurrency = 'COP';
      CalcSettings.decimalComma = true;
      expect(detectCurrency('almuerzo \$12.000'), 'COP');
      expect(formatCurrency(12000, null), '\$12.000');
      expect(formatCurrency(1234.5, 'EUR'), '€1.234,50');
      expect(detectCurrency('taxi 25 dólares'), 'USD');
    });
  });

  group('categories', () {
    test('keywords and tags', () {
      expect(categorize('Uber 12').id, 'transport');
      expect(categorize('almuerzo 12,50').id, 'food');
      expect(categorize('arriendo 800').id, 'home');
      expect(categorize('farmacia 30').id, 'health');
      expect(categorize('algo raro 30').id, 'other');
      expect(categorize('algo 30 #salud').id, 'health');
      expect(categorize('regalo 30 #navidad').name('es'), 'Navidad');
      expect(categorize('uber 12', overrides: {'uber': 'fun'}).id, 'fun');
    });

    test('tags never break the amount', () {
      expect(money('algo 30 #salud'), 30);
    });
  });
}
