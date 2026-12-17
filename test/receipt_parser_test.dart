import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/amount_text.dart';
import 'package:notelink/core/evaluator.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/note_calc.dart';
import 'package:notelink/core/receipt_parser.dart';
import 'package:notelink/core/store.dart';

void main() {
  group('parseLocalizedAmount', () {
    test('handles thousands and decimal separators', () {
      expect(parseLocalizedAmount('59.900'), 59900);
      expect(parseLocalizedAmount('1,234.56'), 1234.56);
      expect(parseLocalizedAmount('1.234,56'), 1234.56);
      expect(parseLocalizedAmount(r'$59.90'), 59.9);
      expect(parseLocalizedAmount('12,50'), 12.5);
      expect(parseLocalizedAmount('0.750'), 0.75);
      expect(parseLocalizedAmount('1.234.567'), 1234567);
      expect(parseLocalizedAmount('1 234,56'), 1234.56);
    });
  });

  group('parseReceiptText', () {
    test('detects label and total a pagar', () {
      const ocr = r'''EXITO
NIT 890.900.608-9
CARRERA 43A # 1-50
LECHE 4.500
ARROZ 3.200
SUBTOTAL 7.700
IVA 0
TOTAL A PAGAR $7.700
EFECTIVO $10.000
CAMBIO $2.300''';
      final result = parseReceiptText(ocr, fallbackLabel: 'Recibo')!;
      expect(result.total, 7700);
      expect(result.label, 'Éxito');
      expect(result.lineText('Recibo'), 'Éxito 7700');
      expect(result.fromTotalKeyword, isTrue);
    });

    test('total on the next line and brand with a number', () {
      const ocr = r'''TIENDAS D1
Calle 10
TOTAL
$ 45.900
GRACIAS''';
      final result = parseReceiptText(ocr, fallbackLabel: 'Recibo')!;
      expect(result.total, 45900);
      expect(result.label, 'D1');
      expect(result.lineText('Recibo'), 'D Uno 45900');
      final note = Note(
        id: 'n1',
        name: 'Compras',
        createdAt: 0,
        lines: [
          NoteLine(id: 'title', kind: LineKind.text, text: 'Compras'),
          NoteLine(id: 'line', kind: LineKind.text, text: result.lineText('Recibo')),
        ],
      );
      expect(computeNote(note, const {}).values[1], 45900);
    });

    test('Colombian thousands with cents', () {
      const ocr = r'''Supermercado La 14
TOTAL $ 1.234.567,50''';
      final result = parseReceiptText(ocr, fallbackLabel: 'Recibo')!;
      expect(result.total, 1234567.5);
      expect(result.label, 'La 14');
      expect(result.lineText('Recibo'), 'La Catorce 1234567.50');
    });

    test('euro suffix', () {
      const ocr = r'''Carrefour
SUBTOTAL 40,00 €
TOTAL 45,50 €''';
      final result = parseReceiptText(ocr, fallbackLabel: 'Recibo')!;
      expect(result.total, 45.5);
      expect(result.currencyCode, 'EUR');
    });

    test('ignores subtotal and picks the real total', () {
      const ocr = r'''SUB TOTAL 90.000
TOTAL 100.000''';
      expect(parseReceiptText(ocr)!.total, 100000);
    });

    test('ignores total items count line', () {
      const ocr = r'''TOTAL 3 ITEMS
TOTAL $ 45.900''';
      expect(parseReceiptText(ocr)!.total, 45900);
    });

    test('falls back to largest amount near the bottom', () {
      const ocr = r'''TIENDA X
CAFE 5.000
ALMUERZO 25.000
PROPINA 2.500
CEL 3001234567''';
      final result = parseReceiptText(ocr, fallbackLabel: 'Recibo')!;
      expect(result.total, 25000);
    });

    test('English grand total', () {
      const ocr = r'''WALMART
SUBTOTAL 80.00
TAX 5.00
GRAND TOTAL $85.00''';
      final result = parseReceiptText(ocr, fallbackLabel: 'Receipt')!;
      expect(result.total, 85);
      expect(result.lineText('Receipt'), 'Walmart 85');
    });

    test('returns null when no plausible amount exists', () {
      expect(parseReceiptText('hola mundo\nsin numeros'), isNull);
      expect(parseReceiptText(''), isNull);
    });
  });

  test('receipt line is inserted before Total and counts as an expense', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    final noteId = store.activeNoteId;
    final note = store.noteById(noteId)!;
    final before = computeNote(note, const {}).spent ?? 0;
    final result = parseReceiptText(
      'EXITO\nTOTAL A PAGAR \$ 45.900',
      fallbackLabel: 'Recibo',
    )!;
    final lineText = result.lineText('Recibo');
    final lineId = store.insertTextLine(noteId, lineText);
    expect(lineId, isNotNull);
    final addedIndex = note.lines.indexWhere((line) => line.id == lineId);
    final totalIndex = note.lines.indexWhere((line) => isTotalLine(line.text));
    expect(addedIndex, lessThan(totalIndex));
    final calc = computeNote(note, const {});
    expect(calc.values[addedIndex], 45900);
    expect(calc.spent, closeTo(before + 45900, 0.01));
  });
}
