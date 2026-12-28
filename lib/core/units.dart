class UnitInfo {
  final String code;
  final String family;
  final double factor;
  final List<String> aliases;
  const UnitInfo(this.code, this.family, this.factor, this.aliases);
}

const List<UnitInfo> units = [
  UnitInfo('lb', 'mass', 0.453592, ['lb', 'lbs', 'libra', 'libras', 'pound', 'pounds']),
  UnitInfo('oz', 'mass', 0.0283495, ['oz', 'onza', 'onzas', 'ounce', 'ounces']),
  UnitInfo('kg', 'mass', 1, ['kg', 'kgs', 'kilo', 'kilos', 'kilogramo', 'kilogramos', 'kilogram', 'kilograms']),
  UnitInfo('g', 'mass', 0.001, ['g', 'gr', 'gramo', 'gramos', 'gram', 'grams']),
  UnitInfo('mg', 'mass', 0.000001, ['mg', 'miligramo', 'miligramos', 'milligram', 'milligrams']),
  UnitInfo('t', 'mass', 1000, ['tonelada', 'toneladas', 'ton', 'tons']),
  UnitInfo('l', 'volume', 1, ['l', 'lt', 'litro', 'litros', 'liter', 'liters', 'litre', 'litres']),
  UnitInfo('ml', 'volume', 0.001, ['ml', 'mililitro', 'mililitros', 'milliliter', 'milliliters']),
  UnitInfo('gal', 'volume', 3.78541, ['gal', 'galon', 'galón', 'galones', 'gallon', 'gallons']),
  UnitInfo('qt', 'volume', 0.946353, ['qt', 'quart', 'quarts']),
  UnitInfo('taza', 'volume', 0.236588, ['taza', 'tazas', 'cup', 'cups']),
  UnitInfo('cda', 'volume', 0.0147868, ['cda', 'cucharada', 'cucharadas', 'tbsp']),
  UnitInfo('u', 'count', 1, ['u', 'unidad', 'unidades', 'und', 'pza', 'pieza', 'piezas', 'unit', 'units']),
  UnitInfo('docena', 'count', 12, ['docena', 'docenas', 'dozen', 'dozens']),
  UnitInfo('m', 'length', 1, ['m', 'metro', 'metros', 'meter', 'meters', 'metre', 'metres']),
  UnitInfo('cm', 'length', 0.01, ['cm', 'centimetro', 'centímetro', 'centimetros', 'centímetros', 'centimeter', 'centimeters']),
  UnitInfo('mm', 'length', 0.001, ['mm', 'milimetro', 'milímetro', 'milimetros', 'milímetros', 'millimeter', 'millimeters']),
  UnitInfo('km', 'length', 1000, ['km', 'kilometro', 'kilómetro', 'kilometros', 'kilómetros', 'kilometer', 'kilometers']),
  UnitInfo('in', 'length', 0.0254, ['in', 'inch', 'inches', 'pulgada', 'pulgadas']),
  UnitInfo('ft', 'length', 0.3048, ['ft', 'foot', 'feet', 'pie', 'pies']),
  UnitInfo('yd', 'length', 0.9144, ['yd', 'yard', 'yards', 'yarda', 'yardas']),
  UnitInfo('mi', 'length', 1609.344, ['mi', 'milla', 'millas', 'mile', 'miles']),
  UnitInfo('m2', 'area', 1, ['m2', 'metro2', 'metros2']),
  UnitInfo('ft2', 'area', 0.092903, ['ft2', 'pie2', 'pies2']),
  UnitInfo('ha', 'area', 10000, ['ha', 'hectarea', 'hectárea', 'hectareas', 'hectáreas', 'hectare', 'hectares']),
  UnitInfo('acre', 'area', 4046.86, ['acre', 'acres']),
];

final Map<String, UnitInfo> _unitByCode = {for (final u in units) u.code: u};
final Map<String, UnitInfo> _unitByAlias = {
  for (final u in units)
    for (final a in u.aliases) a: u
};

final List<String> _aliasesDesc = _unitByAlias.keys.toList()
  ..sort((a, b) => b.length.compareTo(a.length));

const String _letter = r'A-Za-z\u00c0-\u024f';
final String _unitAlt = _aliasesDesc.map(RegExp.escape).join('|');
// A unit only counts right after a number ("3 kg", "2lb"), so everyday
// words that are also unit names ("pie de manzana", "u", "mi") stay text.
final RegExp _unitRe = RegExp('[0-9]\\s*($_unitAlt)(?![$_letter])', caseSensitive: false);
final RegExp _priceAfterRe = RegExp(r'^\s*(?:a|at|@|cada|c\/u|por|x|×|\*)\s*[$€£]?\s*[0-9]', caseSensitive: false);
const String _separator = r'(?:a|at|@|cada|c\/u|por|x|×|\*)';
final RegExp _quantityUnitRe = RegExp(
  '([0-9][0-9.,]*)\\s*($_unitAlt)(?![$_letter])\\s*(?:$_separator\\s*)?(.+)',
  caseSensitive: false,
);

UnitInfo? resolveUnit(String? code) {
  if (code == null) return null;
  final key = code.trim().toLowerCase();
  if (key.isEmpty) return null;
  return _unitByCode[key] ?? _unitByAlias[key];
}

String? detectUnit(String text) {
  if (text.isEmpty) return null;
  for (final match in _unitRe.allMatches(text)) {
    final alias = match.group(1)!.toLowerCase();
    // "1m" / "2.5m" is a million unless a price follows ("2m a 5").
    if (alias == 'm' && !_priceAfterRe.hasMatch(text.substring(match.end))) continue;
    final code = _unitByAlias[alias]?.code;
    if (code != null) return code;
  }
  return null;
}

/// True when [word] is one of the unit names ("kg", "libras").
bool isUnitWord(String word) => _unitByAlias.containsKey(word.toLowerCase());

bool hasUnit(String text) => detectUnit(text) != null;

({String term, String tail}) _takeLeadingTerm(String s) {
  var depth = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth = depth > 0 ? depth - 1 : 0;
    } else if (depth == 0 && i > 0 && (c == '+' || c == '-')) {
      return (term: s.substring(0, i), tail: s.substring(i));
    }
  }
  return (term: s, tail: '');
}

String applyQuantityUnits(String expr) {
  if (expr.isEmpty) return expr;
  final m = _quantityUnitRe.firstMatch(expr);
  if (m == null) return expr;
  final qty = m.group(1)!;
  final rest = m.group(3) ?? m.group(2) ?? '';
  final taken = _takeLeadingTerm(rest);
  final clean = taken.term.replaceAll(RegExp(r'\s*(?:c\/u|cada|each)\s*$', caseSensitive: false), '').trim();
  if (clean.isEmpty) return expr;
  return '${expr.substring(0, m.start)}($qty) * ($clean)${taken.tail}';
}
