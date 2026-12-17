import 'amount_text.dart';
import 'currency.dart';

/// Result of reading the expense total from a receipt's OCR text.
class ReceiptResult {
  final double total;
  final String label;
  final String? currencyCode;
  final String rawAmount;
  final bool fromTotalKeyword;

  const ReceiptResult({
    required this.total,
    required this.label,
    this.currencyCode,
    this.rawAmount = '',
    this.fromTotalKeyword = false,
  });

  /// Text ready to insert in a note line, e.g. `Éxito 45900`.
  String lineText(String fallbackLabel) {
    var name = _safeLineLabel(label.trim().isEmpty ? fallbackLabel.trim() : label.trim());
    if (name.isEmpty) name = _safeLineLabel(fallbackLabel.trim());
    final amount = formatAmountForLine(total);
    return name.isEmpty ? amount : '$name $amount';
  }
}

/// Brands whose name has digits: numbers inside a label make the note's
/// evaluator read them as quantities/units, so the inserted line uses a
/// spoken alias ("D Uno", "La Catorce"). The card still shows the real name.
const Map<String, String> _lineLabelAliases = {
  'D1': 'D Uno',
  'TIENDAS D1': 'D Uno',
  'LA 14': 'La Catorce',
  'SUPERMERCADO LA 14': 'La Catorce',
  'SUPER LA 14': 'La Catorce',
};

String _safeLineLabel(String input) {
  final key = _fold(input.trim()).toUpperCase();
  final alias = _lineLabelAliases[key];
  if (alias != null) return alias;
  var cleaned = input
      .replaceAll(RegExp(r"[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ'\s]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final letters = cleaned.replaceAll(RegExp(r"[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ]"), '');
  if (letters.length < 2) return '';
  if (cleaned.length > 32) cleaned = cleaned.substring(0, 32).trim();
  return cleaned;
}

String _fold(String input) => input
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u')
    .replaceAll('ñ', 'n');

const Map<String, String> _brandNames = {
  'EXITO': 'Éxito',
  'OLIMPICA': 'Olímpica',
  'CARULLA': 'Carulla',
  'SURTIMAX': 'Surtimax',
  'SUPER INTER': 'Súper Inter',
  'SUPERINTER': 'Súper Inter',
  'SUPERMERCADO SUPER INTER': 'Súper Inter',
  'LA 14': 'La 14',
  'SUPERMERCADO LA 14': 'La 14',
  'SUPER LA 14': 'La 14',
  'FARMATODO': 'Farmatodo',
  'CRUZ VERDE': 'Cruz Verde',
  'LOCATEL': 'Locatel',
  'COLSUBSIDIO': 'Colsubsidio',
  'CAFAM': 'Cafam',
  'D1': 'D1',
  'TIENDAS D1': 'D1',
  'ARA': 'Ara',
  'JUMBO': 'Jumbo',
  'METRO': 'Metro',
  'MCDONALDS': "McDonald's",
  "MCDONALD'S": "McDonald's",
  'KFC': 'KFC',
  'BURGER KING': 'Burger King',
  'RAPPI': 'Rappi',
  'TERPEL': 'Terpel',
  'PRIMAX': 'Primax',
  'BIOMAX': 'Biomax',
  'TEXACO': 'Texaco',
  'MOBIL': 'Mobil',
  'ALKOSTO': 'Alkosto',
  'PRICESMART': 'PriceSmart',
  'MAKRO': 'Makro',
  'SURTIMAYORISTA': 'Surtimayorista',
  'PAN PA YA': 'Pan Pa Ya',
  'PANPAYA': 'Pan Pa Ya',
  'STARBUCKS': 'Starbucks',
  'JUAN VALDEZ': 'Juan Valdez',
  'HOME CENTER': 'Home Center',
  'HOMECENTER': 'Home Center',
  'FALABELLA': 'Falabella',
  'EXITO EXPRESS': 'Éxito Express',
  'SUPERMERCADO OLIMPICA': 'Olímpica',
  'OLIMPICA SA': 'Olímpica',
};

final RegExp _strongTotal = RegExp(
  r'\b(?:total\s+a\s+pagar|gran\s+total|total\s+compra|valor\s+total|importe\s+total|total\s+neto|neto\s+a\s+pagar|total\s+final|total\s+general|total\s+factura|total\s+pagar|amount\s+due|grand\s+total|balance\s+due|total\s+to\s+pay|importe\s+a\s+pagar|total\s+d[uú]e)\b',
  caseSensitive: false,
);
final RegExp _weakTotal = RegExp(r'\btotal\b', caseSensitive: false);
final RegExp _totalExclude = RegExp(
  r'\b(?:sub\s*-?\s*total|total\s+(?:de\s+)?(?:articulos|items?|unidades|productos?|ahorro|descuentos?|dcto|iva|impuestos?|excl|exento|bruto|sin\s+iva|antes|puntos|pesos?|kilos?|gramos?|litros?|cantidad|uds?|efectivo|tarjeta|credito|debito|cambio|vuelto|recibido|pagado|propina)|tax\s+total|total\s+tax|total\s+qty|items?\s+total)\b',
  caseSensitive: false,
);

int _totalPriority(String line) {
  final folded = _fold(line);
  if (_totalExclude.hasMatch(folded)) return 0;
  if (_strongTotal.hasMatch(folded)) return 2;
  if (_weakTotal.hasMatch(folded)) return 1;
  return 0;
}

final RegExp _amountRe = RegExp(
  r'(?<![\d.,/:-])(?:\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d{1,3}(?: \d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)(?![\d.,:/%-])',
);

class _AmountToken {
  final String raw;
  final double value;
  final bool hasDecimal;
  final bool hasCurrency;
  final String? currencyCode;
  const _AmountToken({
    required this.raw,
    required this.value,
    required this.hasDecimal,
    required this.hasCurrency,
    this.currencyCode,
  });
}

List<_AmountToken> _extractAmounts(String line) {
  final tokens = <_AmountToken>[];
  for (final match in _amountRe.allMatches(line)) {
    final raw = match.group(0)!;
    // Skip percentages ("15%", "IVA 19 %").
    var after = match.end;
    while (after < line.length && line[after] == ' ') {
      after++;
    }
    if (after < line.length && line[after] == '%') continue;
    final value = parseLocalizedAmount(raw);
    if (value == null || value <= 0) continue;
    final beforeStart = match.start - 7 < 0 ? 0 : match.start - 7;
    final prefix = line.substring(beforeStart, match.start);
    final suffixEnd = match.end + 5 > line.length ? line.length : match.end + 5;
    final suffix = line.substring(match.end, suffixEnd);
    final prefixCode = detectCurrency(prefix);
    final suffixCode = prefixCode == null ? detectCurrency(suffix) : null;
    final code = prefixCode ?? suffixCode;
    tokens.add(
      _AmountToken(
        raw: raw,
        value: value,
        hasDecimal: raw.contains('.') || raw.contains(','),
        hasCurrency: code != null || RegExp(r'[$€£¥]').hasMatch(prefix) || RegExp(r'[$€£¥]').hasMatch(suffix),
        currencyCode: code,
      ),
    );
  }
  return tokens;
}

_AmountToken? _bestAmount(List<_AmountToken> amounts) {
  if (amounts.isEmpty) return null;
  final strong = amounts.where((a) => a.hasCurrency || a.hasDecimal).toList();
  final pool = (strong.isNotEmpty ? strong : amounts).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final real = pool.where((a) => a.value >= 50 || a.hasCurrency || a.hasDecimal).toList();
  return real.isNotEmpty ? real.first : pool.first;
}

class _Candidate {
  final int priority;
  final _AmountToken amount;
  final String matchedLine;
  final int lineIndex;
  const _Candidate(this.priority, this.amount, this.matchedLine, this.lineIndex);
}

String? _detectLabel(List<String> lines) {
  final stop = RegExp(
    r'\b(?:nit|n\.?i\.?t|rut|cc|cedula|factura|recibo|ticket|tel|telefono|cel|celular|direccion|carrera|cra|calle|cll|avenida|av|local|sucursal|fecha|hora|cajero|terminal|autorizacion|resolucion|iva|subtotal|total|www|http|gracias|vuelva|regrese|cambio|efectivo|tarjeta|aprobad|compra|venta|pedido|mesa|orden|cliente|senor|senores|bienvenid)\b',
    caseSensitive: false,
  );
  for (var i = 0; i < lines.length && i < 6; i++) {
    final line = lines[i].trim();
    if (line.length < 2 || line.length > 42) continue;
    final letters = RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]').allMatches(line).length;
    if (letters < 2) continue;
    if (letters / line.length < 0.4) continue;
    if (stop.hasMatch(_fold(line))) continue;
    if (RegExp(r'\d{3,}').hasMatch(line)) continue;
    final cleaned = line
        .replaceAll(RegExp(r"[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ0-9&'\s-]"), ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length < 2) continue;
    return _prettifyLabel(cleaned);
  }
  return null;
}

String _prettifyLabel(String input) {
  final cleaned = input.replaceAll(RegExp(r'\s+'), ' ').trim();
  final key = _fold(cleaned).toUpperCase();
  final brand = _brandNames[key];
  if (brand != null) return brand;
  final hasLower = RegExp(r'[a-záéíóúüñ]').hasMatch(cleaned);
  if (hasLower) return cleaned;
  return cleaned
      .split(' ')
      .map((word) {
        if (word.isEmpty) return word;
        if (RegExp(r'^\d+$').hasMatch(word)) return word;
        return word[0].toUpperCase() + word.substring(1).toLowerCase();
      })
      .join(' ');
}

_Candidate? _fallbackCandidate(List<String> lines) {
  final start = (lines.length * 0.4).floor();
  final excluded = RegExp(
    r'\b(?:nit|tel|telefono|cel|celular|factura|recibo|ticket|autorizacion|aprobacion|terminal|cajero|fecha|hora|cc|cedula|rut|numero|doc|documento|cuenta|tarjeta|visa|mastercard|debito|credito|codigo|referencia|pedido|mesa|orden|subtotal|iva|impuesto|descuento|ahorro|cambio|vuelto|efectivo|recibido|propina|puntos)\b',
    caseSensitive: false,
  );
  _Candidate? best;
  for (var i = lines.length - 1; i >= start; i--) {
    final line = lines[i];
    if (excluded.hasMatch(_fold(line))) continue;
    for (final amount in _extractAmounts(line)) {
      if (amount.value < 1) continue;
      final marked = amount.hasCurrency || amount.hasDecimal;
      if (!marked && (amount.value >= 100000000 || amount.raw.replaceAll(RegExp(r'\D'), '').length > 8)) {
        continue;
      }
      if (best == null) {
        best = _Candidate(0, amount, line, i);
        continue;
      }
      final bestMarked = best.amount.hasCurrency || best.amount.hasDecimal;
      if (marked && !bestMarked) {
        best = _Candidate(0, amount, line, i);
      } else if (marked == bestMarked && amount.value > best.amount.value) {
        best = _Candidate(0, amount, line, i);
      }
    }
  }
  return best;
}

/// Extracts the expense total from recognized receipt text. Returns `null`
/// when no plausible amount can be found.
ReceiptResult? parseReceiptText(String rawText, {String? fallbackLabel}) {
  final lines = rawText
      .replaceAll('\r', '\n')
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
  if (lines.isEmpty) return null;
  final label = _detectLabel(lines) ?? '';
  final candidates = <_Candidate>[];
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final priority = _totalPriority(line);
    if (priority == 0) continue;
    var amounts = _extractAmounts(line);
    var matchedLine = line;
    if (amounts.isEmpty) {
      for (var j = i + 1; j < lines.length && j <= i + 2; j++) {
        final next = lines[j];
        if (_totalPriority(next) != 0) break;
        final nextAmounts = _extractAmounts(next);
        if (nextAmounts.isNotEmpty) {
          amounts = nextAmounts;
          matchedLine = '$line $next';
          break;
        }
      }
    }
    if (amounts.isEmpty) continue;
    final best = _bestAmount(amounts);
    if (best == null) continue;
    candidates.add(_Candidate(priority, best, matchedLine, i));
  }
  _Candidate? chosen;
  if (candidates.isNotEmpty) {
    final strong = candidates.where((c) => c.priority >= 2).toList();
    final pool = (strong.isNotEmpty ? strong : candidates).toList()
      ..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
    final plausible = pool.where((c) {
      final a = c.amount;
      return a.value >= 50 || a.hasCurrency || a.hasDecimal;
    }).toList();
    chosen = (plausible.isNotEmpty ? plausible : pool).last;
  } else {
    chosen = _fallbackCandidate(lines);
  }
  if (chosen == null || chosen.amount.value <= 0) return null;
  final code = chosen.amount.currencyCode ?? detectCurrency(chosen.matchedLine);
  final rounded = (chosen.amount.value * 100).round() / 100;
  return ReceiptResult(
    total: rounded,
    label: label.isEmpty ? (fallbackLabel ?? '') : label,
    currencyCode: code,
    rawAmount: chosen.amount.raw,
    fromTotalKeyword: chosen.priority > 0,
  );
}
