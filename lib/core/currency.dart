import 'calc_settings.dart';

class CurrencyInfo {
  final String code;
  final String symbol;
  final int decimals;

  /// Country (or European Union) whose flag goes with it, as in
  /// assets/flags/. Null for a code the app does not know.
  final String? country;
  const CurrencyInfo(this.code, this.symbol, this.decimals, [this.country]);
}

const Map<String, CurrencyInfo> currencies = {
  'USD': CurrencyInfo('USD', r'$', 2, 'us'),
  'EUR': CurrencyInfo('EUR', '€', 2, 'eu'),
  'GBP': CurrencyInfo('GBP', '£', 2, 'gb'),
  'JPY': CurrencyInfo('JPY', '¥', 0, 'jp'),
  'CNY': CurrencyInfo('CNY', '¥', 2, 'cn'),
  'CAD': CurrencyInfo('CAD', r'C$', 2, 'ca'),
  'AUD': CurrencyInfo('AUD', r'A$', 2, 'au'),
  'CHF': CurrencyInfo('CHF', 'CHF', 2, 'ch'),
  'MXN': CurrencyInfo('MXN', r'MX$', 2, 'mx'),
  'BRL': CurrencyInfo('BRL', r'R$', 2, 'br'),
  'ARS': CurrencyInfo('ARS', r'AR$', 2, 'ar'),
  'CLP': CurrencyInfo('CLP', r'CLP$', 0, 'cl'),
  'COP': CurrencyInfo('COP', r'COL$', 0, 'co'),
  'CUP': CurrencyInfo('CUP', r'CU$', 2, 'cu'),
  'PEN': CurrencyInfo('PEN', 'S/', 2, 'pe'),
  'UYU': CurrencyInfo('UYU', r'UY$', 2, 'uy'),
  'KRW': CurrencyInfo('KRW', '₩', 0, 'kr'),
  'INR': CurrencyInfo('INR', '₹', 2, 'in'),
  'RUB': CurrencyInfo('RUB', '₽', 2, 'ru'),
  'ZAR': CurrencyInfo('ZAR', 'R', 2, 'za'),
  'SEK': CurrencyInfo('SEK', 'kr', 2, 'se'),
  'NOK': CurrencyInfo('NOK', 'kr', 2, 'no'),
  'DKK': CurrencyInfo('DKK', 'kr', 2, 'dk'),
  'PLN': CurrencyInfo('PLN', 'zł', 2, 'pl'),
  'TRY': CurrencyInfo('TRY', '₺', 2, 'tr'),
  'AED': CurrencyInfo('AED', 'AED', 2, 'ae'),
  'SAR': CurrencyInfo('SAR', '﷼', 2, 'sa'),
  'ILS': CurrencyInfo('ILS', '₪', 2, 'il'),
  'THB': CurrencyInfo('THB', '฿', 2, 'th'),
  'VND': CurrencyInfo('VND', '₫', 0, 'vn'),
  'IDR': CurrencyInfo('IDR', 'Rp', 0, 'id'),
  'PHP': CurrencyInfo('PHP', '₱', 2, 'ph'),
  'MYR': CurrencyInfo('MYR', 'RM', 2, 'my'),
  'SGD': CurrencyInfo('SGD', r'S$', 2, 'sg'),
  'HKD': CurrencyInfo('HKD', r'HK$', 2, 'hk'),
  'NZD': CurrencyInfo('NZD', r'NZ$', 2, 'nz'),
};

const CurrencyInfo defaultCurrency = CurrencyInfo('USD', r'$', 2, 'us');

/// Countries that use the dollar without being the United States.
const Set<String> _dollarCountries = {'ec', 'sv', 'pa', 'pr'};

/// Currency of a region code ("CU" → CUP), or null when it is not listed.
String? currencyOfCountry(String region) {
  final country = region.toLowerCase();
  if (_dollarCountries.contains(country)) return 'USD';
  for (final info in currencies.values) {
    if (info.country == country) return info.code;
  }
  return null;
}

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
  [r'CU$', 'CUP'],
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
  r'\b(' + currencies.keys.where((c) => c != 'CUP').join('|') + r')\b',
  caseSensitive: false,
);

/// "cup" is also an English word ("tea cup 5"): in lower case it only means
/// Cuban pesos in Spanish or when that is the user's currency.
final RegExp _cupRe = RegExp(r'\bCUP\b');
final RegExp _anyCaseCupRe = RegExp(r'\bcup\b', caseSensitive: false);
RegExp get _cubanPesoRe =>
    CalcSettings.language == 'es' || CalcSettings.defaultCurrency == 'CUP' ? _anyCaseCupRe : _cupRe;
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
  'peso cubano': 'CUP',
  'pesos cubanos': 'CUP',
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
  if (_cubanPesoRe.hasMatch(text)) return 'CUP';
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
  out = out.replaceAll(_codeRe, '').replaceAll(_cubanPesoRe, '').replaceAll(_singleSymbolRe, '');
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}
