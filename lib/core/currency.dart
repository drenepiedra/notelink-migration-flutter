import 'calc_settings.dart';

class CurrencyInfo {
  final String code;
  final String symbol;
  final int decimals;
  const CurrencyInfo(this.code, this.symbol, this.decimals);
}

const Map<String, CurrencyInfo> currencies = {
  'USD': CurrencyInfo('USD', r'$', 2),
  'EUR': CurrencyInfo('EUR', '€', 2),
  'GBP': CurrencyInfo('GBP', '£', 2),
  'JPY': CurrencyInfo('JPY', '¥', 0),
  'CNY': CurrencyInfo('CNY', '¥', 2),
  'CAD': CurrencyInfo('CAD', r'C$', 2),
  'AUD': CurrencyInfo('AUD', r'A$', 2),
  'CHF': CurrencyInfo('CHF', 'CHF', 2),
  'MXN': CurrencyInfo('MXN', r'MX$', 2),
  'BRL': CurrencyInfo('BRL', r'R$', 2),
  'ARS': CurrencyInfo('ARS', r'AR$', 2),
  'CLP': CurrencyInfo('CLP', r'CLP$', 0),
  'COP': CurrencyInfo('COP', r'COL$', 0),
  'PEN': CurrencyInfo('PEN', 'S/', 2),
  'UYU': CurrencyInfo('UYU', r'UY$', 2),
  'KRW': CurrencyInfo('KRW', '₩', 0),
  'INR': CurrencyInfo('INR', '₹', 2),
  'RUB': CurrencyInfo('RUB', '₽', 2),
  'ZAR': CurrencyInfo('ZAR', 'R', 2),
  'SEK': CurrencyInfo('SEK', 'kr', 2),
  'NOK': CurrencyInfo('NOK', 'kr', 2),
  'DKK': CurrencyInfo('DKK', 'kr', 2),
  'PLN': CurrencyInfo('PLN', 'zł', 2),
  'TRY': CurrencyInfo('TRY', '₺', 2),
  'AED': CurrencyInfo('AED', 'AED', 2),
  'SAR': CurrencyInfo('SAR', '﷼', 2),
  'ILS': CurrencyInfo('ILS', '₪', 2),
  'THB': CurrencyInfo('THB', '฿', 2),
  'VND': CurrencyInfo('VND', '₫', 0),
  'IDR': CurrencyInfo('IDR', 'Rp', 0),
  'PHP': CurrencyInfo('PHP', '₱', 2),
  'MYR': CurrencyInfo('MYR', 'RM', 2),
  'SGD': CurrencyInfo('SGD', r'S$', 2),
  'HKD': CurrencyInfo('HKD', r'HK$', 2),
  'NZD': CurrencyInfo('NZD', r'NZ$', 2),
};

const CurrencyInfo defaultCurrency = CurrencyInfo('USD', r'$', 2);

const Map<String, String> _symbolToCode = {
  r'$': 'USD',
  '€': 'EUR',
  '£': 'GBP',
  '¥': 'JPY',
  '₹': 'INR',
  '₩': 'KRW',
  '₽': 'RUB',
  '₺': 'TRY',
  '₪': 'ILS',
  '฿': 'THB',
  '₫': 'VND',
  '₱': 'PHP',
  '﷼': 'SAR',
};

const List<List<String>> _multiSymbols = [
  [r'CLP$', 'CLP'],
  [r'COL$', 'COP'],
  [r'MX$', 'MXN'],
  [r'AR$', 'ARS'],
  [r'NZ$', 'NZD'],
  [r'HK$', 'HKD'],
  [r'UY$', 'UYU'],
  [r'R$', 'BRL'],
  [r'C$', 'CAD'],
  [r'A$', 'AUD'],
  [r'S$', 'SGD'],
];

final RegExp _codeRe = RegExp(
  r'\b(' + currencies.keys.join('|') + r')\b',
  caseSensitive: false,
);
final RegExp _singleSymbolRe =
    RegExp('[${_symbolToCode.keys.map(RegExp.escape).join()}]');

/// The user's own currency (Settings → Currency), USD when unset.
CurrencyInfo get userCurrency => currencies[CalcSettings.defaultCurrency.toUpperCase()] ?? defaultCurrency;

/// Currencies written with a plain `$` locally (pesos, dollars).
bool _isDollarFamily(CurrencyInfo info) => info.symbol.endsWith(r'$');

/// Code that a bare `$` stands for: the user's currency when it is a peso or
/// dollar, USD otherwise.
String get dollarSignCode => _isDollarFamily(userCurrency) ? userCurrency.code : 'USD';

CurrencyInfo resolveCurrency(String? code) {
  if (code == null) return userCurrency;
  final key = code.trim().toUpperCase();
  if (key.isEmpty) return userCurrency;
  return currencies[key] ?? CurrencyInfo(key, key, 2);
}

/// Symbol shown for [info]: the user's own peso/dollar shows as a plain `$`.
String displaySymbol(CurrencyInfo info) {
  if (info.code == userCurrency.code && _isDollarFamily(info)) return r'$';
  return info.symbol;
}

const Map<String, String> _currencyWords = {
  'dolar': 'USD',
  'dolares': 'USD',
  'dólar': 'USD',
  'dólares': 'USD',
  'dollar': 'USD',
  'dollars': 'USD',
  'bucks': 'USD',
  'euro': 'EUR',
  'euros': 'EUR',
  'sol': 'PEN',
  'soles': 'PEN',
  'reales': 'BRL',
  'libras esterlinas': 'GBP',
  'yenes': 'JPY',
};

final RegExp _currencyWordRe = RegExp(
  r'(?<![A-Za-z\u00c0-\u024f])(' + _currencyWords.keys.join('|') + r'|pesos?)(?![A-Za-z\u00c0-\u024f])',
  caseSensitive: false,
);

String? symbolToCode(String? symbol) {
  if (symbol == null) return null;
  final s = symbol.trim();
  if (s.isEmpty) return null;
  if (currencies.containsKey(s.toUpperCase())) return s.toUpperCase();
  if (s == r'$') return dollarSignCode;
  final direct = _symbolToCode[s];
  if (direct != null) return direct;
  for (final pair in _multiSymbols) {
    if (s.contains(pair[0])) return pair[1];
  }
  return null;
}

String? detectCurrency(String text) {
  if (text.isEmpty) return null;
  final codeMatch = _codeRe.firstMatch(text);
  if (codeMatch != null) return codeMatch.group(1)!.toUpperCase();
  for (final pair in _multiSymbols) {
    if (text.contains(pair[0])) return pair[1];
  }
  final symbolMatch = _singleSymbolRe.firstMatch(text);
  if (symbolMatch != null) {
    final symbol = symbolMatch.group(0)!;
    return symbol == r'$' ? dollarSignCode : _symbolToCode[symbol];
  }
  final word = _currencyWordRe.firstMatch(text);
  if (word != null) {
    final w = word.group(1)!.toLowerCase();
    if (w.startsWith('peso')) {
      return userCurrency.code == 'USD' || !_isDollarFamily(userCurrency) ? null : userCurrency.code;
    }
    return _currencyWords[w];
  }
  return null;
}

String stripCurrencyTokens(String s) {
  var out = s;
  for (final pair in _multiSymbols) {
    out = out.split(pair[0]).join('');
  }
  out = out.replaceAll(_codeRe, '').replaceAll(_singleSymbolRe, '');
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}
