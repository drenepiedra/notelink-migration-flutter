/// Process-wide settings read by the pure calculation engine.
///
/// The store keeps these in sync with the user's preferences; tests can set
/// them directly. Defaults match the historical behaviour (USD, 1,234.56).
class CalcSettings {
  CalcSettings._();

  /// Currency code used when a line does not name one.
  static String defaultCurrency = 'USD';

  /// Display format for numbers: true = `1.234,56`, false = `1,234.56`.
  /// Input is always read leniently (see `normalizeNumberText`).
  static bool decimalComma = false;

  /// Language of the number words (`veinte`, `twenty`): 'es' or 'en'.
  static String language = 'es';

  static void reset() {
    defaultCurrency = 'USD';
    decimalComma = false;
    language = 'es';
  }
}
