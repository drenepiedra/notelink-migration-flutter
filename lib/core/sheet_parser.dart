import 'dart:math' as math;

import 'amount_text.dart';
import 'amounts.dart';
import 'evaluator.dart';
import 'receipt_parser.dart';

/// A line of recognized text with its box on the photo.
class OcrLine {
  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;
  const OcrLine(this.text, this.left, this.top, this.right, this.bottom);

  double get height => (bottom - top).abs();
  double get centerY => (top + bottom) / 2;
}

/// A line of recognized text with the four corners of its (possibly tilted)
/// box, clockwise from the start of the text.
typedef TiltedLine = ({String text, List<math.Point<num>> corners});

/// Turns the lines of a tilted or sideways photo back to horizontal, so the
/// pieces of one written row share the same height and [groupOcrRows] can
/// join them. The tilt is the one most of the text agrees on.
List<OcrLine> straightenLines(List<TiltedLine> lines) {
  final usable = lines.where((l) => l.corners.length == 4 && l.text.trim().isNotEmpty).toList();
  // Sum of the reading directions: long lines weigh more than short ones.
  var dx = 0.0, dy = 0.0;
  for (final line in usable) {
    dx += line.corners[1].x - line.corners[0].x;
    dy += line.corners[1].y - line.corners[0].y;
  }
  final length = math.sqrt(dx * dx + dy * dy);
  final cos = length == 0 ? 1.0 : dx / length;
  final sin = length == 0 ? 0.0 : dy / length;
  return [
    for (final line in usable)
      () {
        final xs = [for (final p in line.corners) p.x * cos + p.y * sin];
        final ys = [for (final p in line.corners) p.y * cos - p.x * sin];
        return OcrLine(line.text, xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max));
      }(),
  ];
}

/// Groups OCR lines into visual rows. Handwritten lists and receipts often
/// come back as two columns (descriptions on the left, amounts on the
/// right); joining pieces that share a row rebuilds "taxi 8.000".
List<String> groupOcrRows(List<OcrLine> lines) {
  final items = lines.where((l) => l.text.trim().isNotEmpty).toList()
    ..sort((a, b) => a.centerY.compareTo(b.centerY));
  if (items.isEmpty) return const [];
  final heights = items.map((l) => l.height).toList()..sort();
  final median = heights[heights.length ~/ 2];
  final tolerance = median <= 0 ? 8.0 : median * 0.55;
  final rows = <List<OcrLine>>[];
  for (final line in items) {
    List<OcrLine>? target;
    for (final row in rows.reversed.take(3)) {
      final cy = row.map((l) => l.centerY).reduce((a, b) => a + b) / row.length;
      if ((cy - line.centerY).abs() <= tolerance) {
        target = row;
        break;
      }
    }
    if (target != null) {
      target.add(line);
    } else {
      rows.add([line]);
    }
  }
  return [
    for (final row in rows)
      (row..sort((a, b) => a.left.compareTo(b.left))).map((l) => l.text.trim()).join(' '),
  ];
}

/// One expense found on the photo, ready to become a note line.
class ScannedExpense {
  String text;

  /// Null for a plain text line copied from a handwritten note.
  final double? amount;
  final bool income;
  bool selected;
  ScannedExpense({required this.text, required this.amount, this.income = false, this.selected = true});
}

class SheetScan {
  /// Heading written at the top of the sheet ("Gastos semana"), if any.
  final String? title;
  final List<ScannedExpense> items;

  /// Total printed or written on the sheet ("TOTAL 45.900"), if any.
  final double? writtenTotal;

  /// Store name when the photo is a printed receipt.
  final String? storeName;

  const SheetScan({this.title, required this.items, this.writtenTotal, this.storeName});

  double get itemsSum => items.fold(0.0, (sum, i) => sum + (i.income ? 0 : (i.amount ?? 0)));

  bool get isEmpty => title == null && items.isEmpty;
}

// Rows that are never an expense, on any photo.
final RegExp _noiseRe = RegExp(
  r'\b(?:nit|n\.?i\.?t|rut|rfc|cuit|cufe|dian|resolucion|autorizacion|aprobacion|cajero|terminal|www|http|gracias|vuelva|subtotal|sub\s*total|iva|impoconsumo|cambio|vuelto|transaccion|regimen)\b',
  caseSensitive: false,
);

// Extra rows to skip when the photo is a printed receipt (payment method,
// address, codes). On a handwritten sheet "tarjeta 200" is an expense.
final RegExp _receiptNoiseRe = RegExp(
  r'\b(?:tarjeta|visa|mastercard|debito|credito|efectivo|recibido|descuento|ahorro|ahorraste|puntos|tel|telefono|cel|celular|direccion|carrera|cra|calle|cll|avenida|av|factura|fact|ticket|cliente|vendedor|codigo|cod|referencia|ref|pedido|mesa|orden|hora|caja|sucursal|cc|cedula|articulos|items|base)\b',
  caseSensitive: false,
);

final RegExp _receiptMarkerRe = RegExp(
  r'\b(?:nit|rut|rfc|cuit|cufe|iva|subtotal|factura|cambio|vuelto|cajero|resolucion)\b',
  caseSensitive: false,
);

final RegExp _totalRe = RegExp(
  r'^\s*(?:gran\s+total|total\s+a\s+pagar|total\s+compra|total\s+general|valor\s+total|total|suma|sumatoria|neto\s+a\s+pagar)\b',
  caseSensitive: false,
);

String _fold(String input) => input
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u')
    .replaceAll('ñ', 'n');

/// Fixes common OCR slips inside numbers: `1O.5OO` → `10.500`,
/// `l2,50` → `12,50`, `$ 8.000-` → `$ 8.000`.
String cleanOcrRow(String row) {
  var s = row.replaceAll(RegExp(r'\s+'), ' ').trim();
  // Letters that look like digits, inside tokens that are clearly numbers.
  s = s.split(' ').map((token) {
    // A zero inside a word is the letter: "almuerz0", "arr0z". Not in "IO00",
    // where every letter can be a digit: that is 1000.
    if (!RegExp(r'^[oOlI0]+$').hasMatch(token) &&
        RegExp(r'^[A-Za-z\u00c0-\u024f0]+$').hasMatch(token) &&
        _letters.hasMatch(token)) {
      return token.replaceAll('0', token == token.toUpperCase() ? 'O' : 'o');
    }
    // Open zeros and a Z that reads as 2: "5ou" → "500", "ARRO2" → "ARROZ".
    if (RegExp(r'^\d[\doOuUQD]{2,}$').hasMatch(token)) return token.replaceAll(RegExp('[oOuUQD]'), '0');
    if (RegExp(r'^[A-Z\u00c0-\u00dd]{4,}2$').hasMatch(token)) return '${token.substring(0, token.length - 1)}Z';
    if (!RegExp(r'\d').hasMatch(token)) return token;
    if (!RegExp(r'^[$€£]?[\doOlI|.,]+[-=_*.]*$').hasMatch(token)) return token;
    return token.replaceAll(RegExp('[oO]'), '0').replaceAll(RegExp('[lI|]'), '1');
  }).join(' ');
  // Spaces inside a grouped amount: "12. 500" / "12 .500".
  s = s.replaceAllMapped(RegExp(r'(\d)\s*([.,])\s+(\d{3})(?!\d)'), (m) => '${m[1]}${m[2]}${m[3]}');
  // Trailing marks after an amount ("8.000-", "12,50=", "45.900.-").
  s = s.replaceAll(RegExp(r'(?<=\d)[.,]?[-=_*]+(?=\s|$)'), '');
  // Leaders between a description and its amount ("Taxi ....... 8.000").
  s = s.replaceAll(RegExp(r'(?<=[A-Za-z\u00c0-\u024f)])\s*[.·_:-]{2,}\s*'), ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

final RegExp _amountTokenRe = RegExp(r'(?<![\d.,])\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?(?![\d])|(?<![\d.,])\d+(?:[.,]\d{1,2})?(?![\d])');
final RegExp _letters = RegExp(r'[A-Za-z\u00c0-\u024f]{2,}');

bool _hasLetters(String s) => _letters.hasMatch(s);

/// The last plausible amount in [row] (skips barcodes and long codes).
({double value, int start, int end})? _lastAmount(String row) {
  ({double value, int start, int end})? found;
  for (final m in _amountTokenRe.allMatches(row)) {
    final raw = m.group(0)!;
    if (raw.replaceAll(RegExp(r'\D'), '').length > 9) continue;
    var after = m.end;
    while (after < row.length && row[after] == ' ') {
      after++;
    }
    if (after < row.length && row[after] == '%') continue;
    final value = parseLocalizedAmount(raw);
    if (value == null || value <= 0) continue;
    found = (value: value, start: m.start, end: m.end);
  }
  return found;
}

String _prettyLabel(String raw) {
  var s = raw
      .replaceAll(RegExp(r'[$€£]'), ' ')
      .replaceAll(RegExp(r'^\s*[\d\s.,x*×-]+(?=[A-Za-z\u00c0-\u024f])'), '')
      .replaceAll(RegExp(r'[^A-Za-z\u00c0-\u024f0-9#+/&\s-]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.length > 40) s = s.substring(0, 40).trim();
  if (s.isEmpty) return s;
  final hasLower = RegExp(r'[a-záéíóúüñ]').hasMatch(s);
  if (!hasLower) s = s.toLowerCase();
  return s[0].toUpperCase() + s.substring(1);
}

/// Reads a photo of a handwritten note or a receipt. [rows] are the visual
/// rows from [groupOcrRows] (or plain OCR lines).
///
/// On a handwritten page every line is kept, in order, so the whole note is
/// copied (lines with an amount are marked as expenses). On a printed
/// receipt only the item lines are kept.
SheetScan parseExpenseSheet(List<String> rows) {
  final cleaned = rows.map(cleanOcrRow).where((r) => r.isNotEmpty).toList();
  final printedReceipt = cleaned.any((r) => _receiptMarkerRe.hasMatch(_fold(r)));
  final items = <ScannedExpense>[];
  String? title;
  String? pendingLabel;
  double? writtenTotal;

  void addItem(String text, double amount, {bool income = false}) {
    if (amount <= 0 || amount >= 1e9) return;
    items.add(ScannedExpense(text: text, amount: (amount * 100).round() / 100, income: income));
  }

  void addText(String text) {
    if (title == null && items.isEmpty) {
      title = text;
      return;
    }
    // Receipts: headers, addresses and slogans are not part of the note.
    if (printedReceipt) return;
    items.add(ScannedExpense(text: _keepAsWritten(text), amount: null));
  }

  void flushPending() {
    final label = pendingLabel;
    pendingLabel = null;
    if (label != null) addText(label);
  }

  var awaitingTotal = false;
  for (final row in cleaned) {
    final folded = _fold(row);
    final hasDigit = RegExp(r'\d').hasMatch(row);
    if (_totalRe.hasMatch(folded)) {
      flushPending();
      final amount = _lastAmount(row);
      if (amount != null) writtenTotal = amount.value;
      awaitingTotal = amount == null;
      continue;
    }
    if (awaitingTotal) {
      awaitingTotal = false;
      if (!_hasLetters(row)) {
        final amount = _lastAmount(row);
        if (amount != null) {
          writtenTotal = amount.value;
          continue;
        }
      }
    }
    if (_noiseRe.hasMatch(folded) || (printedReceipt && _receiptNoiseRe.hasMatch(folded))) {
      flushPending();
      continue;
    }
    if (!hasDigit) {
      if (!_hasLetters(row)) continue;
      // Either plain text or a description whose amount is on the next row.
      flushPending();
      pendingLabel = row;
      continue;
    }
    if (!_hasLetters(row)) {
      final amount = _lastAmount(row);
      final isDateOrTime = row.contains('/') || row.contains(':');
      if (pendingLabel != null && amount != null && !isDateOrTime) {
        // Only an amount: it belongs to the description on the row above.
        addItem('${_prettyLabel(pendingLabel!)} ${formatAmountForLine(amount.value)}', amount.value,
            income: isIncomeLine(pendingLabel!));
        pendingLabel = null;
      } else {
        flushPending();
        if (!printedReceipt) addText(row);
      }
      continue;
    }
    flushPending();

    // The note engine reads the row as written ("uber 8 mil ayer", "2x10").
    final analysis = analyzeLine(row, EvalContext());
    final income = isIncomeLine(row);
    if (analysis.kind == AmountKind.money && analysis.value != null && analysis.value! > 0) {
      addItem(_keepAsWritten(row), analysis.value!, income: income);
      continue;
    }
    if (!printedReceipt) {
      // Handwritten text with numbers that are not an amount ("3 huevos",
      // "llamar el 15"): copy it as written.
      addText(row);
      continue;
    }
    // Receipt rows like "1 LECHE ENTERA 1L 4.500": description + last amount.
    final amount = _lastAmount(row);
    if (amount == null) continue;
    final label = _prettyLabel(row.substring(0, amount.start));
    if (label.isEmpty || !_hasLetters(label)) continue;
    addItem('${income && !label.startsWith('+') ? '+' : ''}$label ${formatAmountForLine(amount.value)}', amount.value,
        income: income);
  }
  flushPending();

  String? storeName;
  // A printed total far above what was read means the items were not
  // legible (store name, address...): keep only the total.
  final sum = items.fold(0.0, (a, i) => a + (i.income ? 0 : (i.amount ?? 0)));
  if (writtenTotal != null && sum < writtenTotal * 0.2) {
    if (printedReceipt) {
      items.removeWhere((i) => i.amount != null);
    } else {
      // Keep the words, drop the misread amounts.
      for (var i = 0; i < items.length; i++) {
        if (items[i].amount != null) items[i] = ScannedExpense(text: items[i].text, amount: null);
      }
    }
  }
  if (items.every((i) => i.amount == null) && (printedReceipt || writtenTotal != null)) {
    // A printed receipt whose items could not be read: keep its total.
    final receipt = parseReceiptText(rows.join('\n'));
    if (receipt != null && (printedReceipt || writtenTotal != null)) {
      storeName = receipt.label.trim().isEmpty ? null : receipt.label;
      items.add(ScannedExpense(text: receipt.lineText(storeName ?? 'Recibo'), amount: receipt.total));
      writtenTotal ??= receipt.total;
    }
  }
  return SheetScan(
    title: title == null ? null : _keepAsWritten(title!),
    items: items,
    writtenTotal: writtenTotal,
    storeName: storeName,
  );
}

/// The row as the person wrote it, minus currency noise the OCR adds.
String _keepAsWritten(String row) {
  var s = row.replaceAll(RegExp(r'\s+'), ' ').trim();
  final letters = RegExp(r'[A-Za-z\u00c0-\u024f]').allMatches(s).length;
  final upper = RegExp(r'[A-ZÁÉÍÓÚÜÑ]').allMatches(s).length;
  if (letters > 3 && upper == letters) s = s.toLowerCase();
  if (s.isNotEmpty && RegExp(r'[a-záéíóúüñ]').hasMatch(s[0])) s = s[0].toUpperCase() + s.substring(1);
  return s;
}
