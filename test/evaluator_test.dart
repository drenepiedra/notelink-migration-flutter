import 'package:flutter_test/flutter_test.dart';
import 'package:notelink/core/currency.dart';
import 'package:notelink/core/evaluator.dart';
import 'package:notelink/core/units.dart';

void main() {
  group('isTotalLine', () {
    test('matches Total with optional amount', () {
      expect(isTotalLine('Total'), isTrue);
      expect(isTotalLine('  TOTAL  '), isTrue);
      expect(isTotalLine('Total 1000'), isTrue);
      expect(isTotalLine('total 1,000 + 500'), isTrue);
      expect(isTotalLine('Total 1000 EUR'), isTrue);
      expect(isTotalLine('Total 3k'), isTrue);
      expect(isTotalLine('Totals'), isFalse);
      expect(isTotalLine('Subtotal'), isFalse);
      expect(isTotalLine('Total gastos'), isFalse);
    });
  });

  group('evaluateLine basics', () {
    test('evaluates labels and arithmetic', () {
      expect(evaluateLine('Rent 450'), 450);
      expect(evaluateLine('Groceries 82.50'), 82.5);
      expect(evaluateLine('100 arroz'), 100);
      expect(evaluateLine('100 + 50 arroz'), 150);
      expect(evaluateLine('100 arroz + 50 leche'), 150);
      expect(evaluateLine('Gas 40 + 35'), 75);
      expect(evaluateLine('10 - 4 - 1'), 5);
      expect(evaluateLine('Coffee 3.20 × 8'), 25.6);
      expect(evaluateLine('100 ÷ 4'), 25);
      expect(evaluateLine('3.20 x 8'), 25.6);
      expect(evaluateLine('9 − 4'), 5);
      expect(evaluateLine('2 + 3 * 4'), 14);
      expect(evaluateLine('(2 + 3) * 4'), 20);
      expect(evaluateLine('-(3 + 2)'), -5);
      expect(evaluateLine('Salary 1,200'), 1200);
    });

    test('never throws on invalid lines', () {
      expect(evaluateLine('Hello world'), isNull);
      expect(evaluateLine(''), isNull);
      expect(evaluateLine('10 / 0'), isNull);
      expect(evaluateLine('(2 + 3'), isNull);
      expect(evaluateLine('2..5 + 1'), isNull);
    });
  });

  group('percentages', () {
    test('percent of and calculator semantics', () {
      expect(evaluateLine('Tip 15% of 82.50'), 12.38);
      expect(evaluateLine('Propina 15% de 82.50'), 12.38);
      expect(evaluateLine('10%'), 0.1);
      expect(evaluateLine('100 + 10%'), 110);
      expect(evaluateLine('100 - 10%'), 90);
      expect(evaluateLine('200 * 10%'), 20);
      expect(evaluateLine('10% of 2k'), 200);
    });
  });

  group('Total and variables', () {
    test('resolves Total and variables', () {
      final ctx = EvalContext(totalValue: 645.1);
      expect(evaluateLine('Total', ctx), 645.1);
      expect(evaluateLine('Salary 1200 − Total', ctx), 554.9);
      expect(evaluateLine('Salary 1200 − Total', emptyContext), isNull);
      final vars = EvalContext(variables: {'sueldo': 1200});
      expect(evaluateLine('Sueldo − 100', vars), 1100);
      expect(evaluateLine('SUELDO + 1', vars), 1201);
      expect(evaluateLine('Regalo de cumpleaños 25', emptyContext), 25);
      final gastos = EvalContext(variables: {'gastos': 5000});
      expect(evaluateLine('Gastos 5000', gastos), 5000);
      expect(evaluateLine('5000 gastos', gastos), 5000);
      expect(evaluateLine('5000 de gastos', gastos), 5000);
      expect(evaluateLine('Gastos + 5000', gastos), 10000);
    });
  });

  group('splitLabelAndExpr', () {
    test('splits label and expression', () {
      final a = splitLabelAndExpr('Gasolina 40 + 35');
      expect(a.label, 'Gasolina');
      expect(a.expr, '40 + 35');
      final b = splitLabelAndExpr('Sueldo − Total', {'sueldo': 1200});
      expect(b.label, 'Sueldo');
      expect(b.expr, 'Sueldo − Total');
      final c = splitLabelAndExpr('Gastos 5000', {'gastos': 5000});
      expect(c.label, 'Gastos');
      expect(c.expr, '5000');
    });
  });

  test('budget references', () {
    expect(isBudgetReference('Salary 1200 − Total'), isTrue);
    expect(isBudgetReference('Presupuesto 150'), isTrue);
    expect(isBudgetReference('Gas 40 + 35'), isFalse);
  });

  group('formatCurrency', () {
    test('formats symbols, grouping and negatives', () {
      expect(formatCurrency(1200), r'$1,200.00');
      expect(formatCurrency(25.6), r'$25.60');
      expect(formatCurrency(0), r'$0.00');
      expect(formatCurrency(-11.4), '\$${minusSign}11.40');
      expect(formatCurrency(1200, 'EUR'), '€1,200.00');
      expect(formatCurrency(1200, 'JPY'), '¥1,200');
      expect(formatCurrency(1200, 'XYZ'), 'XYZ1,200.00');
      expect(formatCurrency(1000, null, false), r'$1,000');
      expect(formatCurrency(1000.4, null, false), r'$1,000');
      expect(formatCurrency(1000.5, null, false), r'$1,001');
      expect(formatCurrency(25.6, 'EUR', false), '€26');
      expect(formatCurrency(-11.4, null, false), '\$${minusSign}11');
    });
  });

  group('currency detection', () {
    test('codes and symbols', () {
      expect(detectCurrency('Pago 20 EUR'), 'EUR');
      expect(detectCurrency('usd 20'), 'USD');
      expect(detectCurrency('Hello world'), isNull);
      expect(detectCurrency('€20'), 'EUR');
      expect(detectCurrency('Pan 2 €'), 'EUR');
      expect(symbolToCode(r'$'), 'USD');
      expect(symbolToCode('EUR'), 'EUR');
      expect(symbolToCode(null), isNull);
      expect(resolveCurrency('JPY').decimals, 0);
      expect(resolveCurrency('EUR').decimals, 2);
      expect(resolveCurrency(null).code, 'USD');
    });

    test('currency tokens are ignored', () {
      expect(evaluateLine('Café 3.20 EUR'), 3.2);
      expect(evaluateLine('USD 20 + 5'), 25);
      expect(evaluateLine('Pan 2 €'), 2);
      expect(evaluateLine('EUR Café 3.20'), 3.2);
    });
  });

  group('units', () {
    test('detect and resolve', () {
      expect(detectUnit('Pollo 50lb'), 'lb');
      expect(detectUnit('Arroz 3 KG'), 'kg');
      expect(detectUnit('Queso 8 oz'), 'oz');
      expect(detectUnit('Hello world'), isNull);
      expect(detectUnit('Carne 2 libras'), 'lb');
      expect(detectUnit('Leche 1 litro'), 'l');
      expect(detectUnit('Tornillos 3 unidades'), 'u');
      expect(resolveUnit('lb')?.family, 'mass');
      expect(resolveUnit('oz')?.code, 'oz');
      expect(resolveUnit('nope'), isNull);
    });

    test('quantity rewrite and evaluation', () {
      expect(applyQuantityUnits('50lb a 4'), '(50) * (4)');
      expect(applyQuantityUnits('50 lb @ \$4'), '(50) * (\$4)');
      expect(applyQuantityUnits('3 kg x 2.5'), '(3) * (2.5)');
      expect(applyQuantityUnits('1,200 lb a 4'), '(1,200) * (4)');
      expect(applyQuantityUnits('50 lb'), '50 lb');
      expect(evaluateLine('Pollo 50lb a 4'), 200);
      expect(evaluateLine('Pollo 50 lb a 4'), 200);
      expect(evaluateLine('Arroz 3 kg a 2.5'), 7.5);
      expect(evaluateLine('Carne 2 libras a 6'), 12);
      expect(evaluateLine('Queso 8 oz @ 1.5'), 12);
      expect(evaluateLine('Leche 3 l a 2 USD'), 6);
      expect(evaluateLine('Pollo 50lb x 4'), 200);
      expect(evaluateLine('Pollo 50 lb'), isNull);
      expect(evaluateLine('Arroz 2 kg'), isNull);
      expect(evaluateLine('Pollo 50lb a 4 + 10'), 210);
    });
  });

  test('income marker', () {
    expect(isIncomeLine('+ Sueldo 5000'), isTrue);
    expect(isIncomeLine('  +50'), isTrue);
    expect(isIncomeLine('+3k'), isTrue);
    expect(isIncomeLine('Gas 40 + 35'), isFalse);
    expect(isIncomeLine('// + nota'), isFalse);
  });

  group('magnitude shorthands', () {
    test('expands k and m', () {
      expect(evaluateLine('3k'), 3000);
      expect(evaluateLine('Bono 1.5k'), 1500);
      expect(evaluateLine('1m'), 1000000);
      expect(evaluateLine('Casa 2.5M'), 2500000);
      expect(evaluateLine('+ Sueldo 3k'), 3000);
      expect(evaluateLine('2k + 500'), 2500);
      expect(evaluateLine('3 kg a 2k'), 6000);
      expect(evaluateLine('Tela 3 m'), isNull);
      expect(evaluateLine('Tela 3m a 5'), 15);
      expect(evaluateLine('Viaje 3km'), isNull);
    });
  });

  test('income variable references', () {
    final ctx = EvalContext(totalValue: 180, variables: {'sueldo': 5000});
    expect(evaluateLine('+ Sueldo − Total', ctx), 4820);
  });

  group('what if', () {
    test('marker detection and evaluation', () {
      expect(isWhatIfLine('? Zapatillas 60'), isTrue);
      expect(isWhatIfLine('  ? 60'), isTrue);
      expect(isWhatIfLine('Pan 60'), isFalse);
      expect(stripWhatIfMarker('? Zapatillas 60'), 'Zapatillas 60');
      expect(stripWhatIfMarker('  ?60'), '60');
      expect(evaluateLine('? Zapatillas 60'), 60);
      expect(evaluateLine('? 60 + 20'), 80);
      expect(evaluateLine('?'), isNull);
      final ctx = EvalContext(totalValue: 200, variables: {'sueldo': 500});
      expect(evaluateLine('? Sueldo - Total', ctx), 300);
    });
  });

  group('aggregate kinds', () {
    test('detects bare summary lines', () {
      expect(parseAggregateKind('Total gastos'), 'spent');
      expect(parseAggregateKind('total gasto'), 'spent');
      expect(parseAggregateKind('TOTAL SPENT'), 'spent');
      expect(parseAggregateKind('Total expenses'), 'spent');
      expect(parseAggregateKind('Total ingresos'), 'income');
      expect(parseAggregateKind('Total income'), 'income');
      expect(parseAggregateKind('Total balance'), 'balance');
      expect(parseAggregateKind('  Total balance  '), 'balance');
      expect(parseAggregateKind('Total'), isNull);
      expect(parseAggregateKind('Total 100'), isNull);
      expect(parseAggregateKind('Total gastos 100'), isNull);
      expect(parseAggregateKind('Subtotal gastos'), isNull);
    });
  });
}
