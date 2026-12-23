/// Automatic expense categories, inferred from the words of a line.
///
/// Nothing is stored: the category is recomputed from the text each time,
/// so editing a line re-categorizes it. A `#tag` in the line wins over the
/// keywords (`#comida`, `#salud`, or any custom tag).
class ExpenseCategory {
  final String id;
  final String es;
  final String en;
  final String emoji;
  final List<String> keywords;
  const ExpenseCategory(this.id, this.es, this.en, this.emoji, this.keywords);

  String name(String language) => language == 'es' ? es : en;
}

const ExpenseCategory otherCategory = ExpenseCategory('other', 'Otros', 'Other', '📦', []);
const ExpenseCategory incomeCategory = ExpenseCategory('income', 'Ingresos', 'Income', '💰', []);

const List<ExpenseCategory> expenseCategories = [
  ExpenseCategory('food', 'Comida', 'Food', '🍽️', [
    'almuerzo', 'desayuno', 'cena', 'comida', 'cafe', 'café', 'restaurante', 'pizza', 'hamburguesa',
    'empanada', 'empanadas', 'arepa', 'arepas', 'panaderia', 'panadería', 'helado', 'postre', 'pie',
    'tinto', 'jugo', 'gaseosa', 'refresco', 'snack', 'mecato', 'onces', 'merienda', 'domicilio', 'rappi',
    'ifood', 'pedidosya', 'didi food', 'uber eats', 'lunch', 'dinner', 'breakfast', 'coffee', 'food',
    'restaurant', 'burger', 'sushi', 'tacos', 'pollo', 'cerveza', 'cervezas', 'trago', 'tragos', 'bar',
    'starbucks', 'mcdonalds', 'kfc', 'subway', 'frisby', 'corral', 'crepes',
  ]),
  ExpenseCategory('groceries', 'Mercado', 'Groceries', '🛒', [
    'mercado', 'super', 'súper', 'supermercado', 'tienda', 'abarrotes', 'despensa', 'verduras', 'frutas',
    'pan', 'carne', 'leche', 'huevos', 'arroz', 'papa', 'papas', 'queso', 'groceries', 'grocery', 'market',
    'exito', 'éxito', 'olimpica', 'olímpica', 'carulla', 'd1', 'ara', 'jumbo', 'walmart', 'costco',
    'mercadona', 'lider', 'líder', 'tottus', 'plaza vea', 'oxxo', 'soriana', 'chedraui', 'aldi', 'lidl',
  ]),
  ExpenseCategory('transport', 'Transporte', 'Transport', '🚕', [
    'uber', 'taxi', 'didi', 'cabify', 'indriver', 'bus', 'buseta', 'metro', 'transmilenio', 'pasaje',
    'pasajes', 'gasolina', 'gas station', 'combustible', 'diesel', 'peaje', 'peajes', 'parqueadero',
    'parqueo', 'estacionamiento', 'parking', 'tren', 'vuelo', 'avion', 'avión', 'aerolinea', 'moto',
    'carro', 'auto', 'coche', 'mecanico', 'mecánico', 'taller', 'llantas', 'soat', 'lavado', 'fuel',
    'gas', 'train', 'flight', 'toll', 'subte', 'colectivo', 'micro', 'bici', 'scooter',
  ]),
  ExpenseCategory('home', 'Hogar', 'Home', '🏠', [
    'arriendo', 'alquiler', 'renta', 'rent', 'hipoteca', 'mortgage', 'administracion', 'administración',
    'condominio', 'expensas', 'luz', 'agua', 'energia', 'energía', 'electricidad', 'gas natural',
    'internet', 'wifi', 'telefono', 'teléfono', 'celular', 'claro', 'movistar', 'tigo', 'entel',
    'aseo', 'limpieza', 'muebles', 'ferreteria', 'ferretería', 'reparacion', 'reparación', 'electricity',
    'water', 'utilities', 'phone', 'cable',
  ]),
  ExpenseCategory('health', 'Salud', 'Health', '💊', [
    'farmacia', 'drogueria', 'droguería', 'medicina', 'medicinas', 'medicamento', 'medicamentos',
    'doctor', 'medico', 'médico', 'consulta', 'cita', 'odontologo', 'odontólogo', 'dentista', 'eps',
    'seguro medico', 'laboratorio', 'examen', 'examenes', 'exámenes', 'psicologo', 'psicólogo', 'terapia',
    'gimnasio', 'gym', 'pharmacy', 'medicine', 'hospital', 'clinica', 'clínica', 'lentes', 'optica',
    'óptica', 'vitaminas',
  ]),
  ExpenseCategory('fun', 'Ocio', 'Leisure', '🎬', [
    'cine', 'netflix', 'spotify', 'disney', 'hbo', 'prime', 'youtube', 'concierto', 'fiesta',
    'rumba', 'juego', 'juegos', 'videojuego', 'playstation', 'xbox', 'steam', 'viaje', 'vacaciones',
    'hotel', 'airbnb', 'paseo', 'teatro', 'museo', 'boletas', 'entradas', 'movie', 'movies', 'trip',
    'travel', 'party', 'games', 'tickets',
  ]),
  ExpenseCategory('shopping', 'Compras', 'Shopping', '🛍️', [
    'ropa', 'zapatos', 'tenis', 'camisa', 'pantalon', 'pantalón', 'vestido', 'chaqueta', 'regalo',
    'regalos', 'amazon', 'mercadolibre', 'mercado libre', 'shein', 'temu', 'aliexpress', 'falabella',
    'zara', 'celular nuevo', 'audifonos', 'audífonos', 'computador', 'laptop', 'clothes', 'shoes', 'gift',
    'gifts', 'shopping', 'maquillaje', 'perfume', 'peluqueria', 'peluquería', 'barberia', 'barbería',
    'corte', 'uñas',
  ]),
  ExpenseCategory('education', 'Educación', 'Education', '📚', [
    'colegio', 'universidad', 'matricula', 'matrícula', 'pension', 'pensión', 'curso', 'cursos', 'libro',
    'libros', 'utiles', 'útiles', 'clase', 'clases', 'udemy', 'platzi', 'school', 'college', 'tuition',
    'course', 'books',
  ]),
  ExpenseCategory('debt', 'Deudas y finanzas', 'Debt & finance', '💳', [
    'tarjeta', 'credito', 'crédito', 'prestamo', 'préstamo', 'cuota', 'deuda', 'banco', 'interes',
    'intereses', 'comision', 'comisión', 'seguro', 'impuesto', 'impuestos', 'predial', 'multa', 'ahorro',
    'inversion', 'inversión', 'card', 'loan', 'debt', 'bank', 'insurance', 'tax', 'taxes', 'savings',
  ]),
  ExpenseCategory('pets', 'Mascotas', 'Pets', '🐾', [
    'perro', 'gato', 'mascota', 'mascotas', 'veterinario', 'veterinaria', 'concentrado', 'croquetas',
    'arena', 'pet', 'pets', 'dog', 'cat', 'vet',
  ]),
];

/// Words that make a line income even without the `+` prefix.
const List<String> incomeKeywords = [
  'sueldo', 'salario', 'nomina', 'nómina', 'quincena', 'me pagaron', 'pagaron', 'cobre', 'cobré',
  'venta', 'ventas', 'vendi', 'vendí', 'reembolso', 'devolucion', 'devolución', 'me devolvieron',
  'ingreso', 'ingresos', 'bono', 'aguinaldo', 'prima', 'honorarios', 'freelance', 'gane', 'gané',
  'recibi', 'recibí', 'transferencia recibida', 'salary', 'paycheck', 'payday', 'income', 'refund',
  'sold', 'bonus', 'earned', 'got paid', 'received',
];

String _fold(String w) => w
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

final Map<String, ExpenseCategory> _byId = {
  for (final c in expenseCategories) c.id: c,
  otherCategory.id: otherCategory,
  incomeCategory.id: incomeCategory,
};

final Map<String, ExpenseCategory> _byName = {
  for (final c in [...expenseCategories, otherCategory, incomeCategory]) ...{
    _fold(c.id): c,
    _fold(c.es): c,
    _fold(c.en): c,
  },
};

ExpenseCategory categoryById(String id) => _byId[id] ?? otherCategory;

bool _containsPhrase(String foldedText, String phrase) {
  final p = _fold(phrase);
  return RegExp('(?:^|[^a-z0-9ñ])${RegExp.escape(p)}(?![a-z0-9ñ])').hasMatch(foldedText);
}

/// Words of a line without numbers, symbols, `#tags` and the `+`/`?` marks.
String wordsOf(String text) => _fold(text)
    .replaceAll(RegExp(r'#\S+'), ' ')
    .replaceAll(RegExp(r'[^a-z0-9ñ\s]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// `#tag` written in the line, if any (without the `#`).
String? hashTagOf(String text) {
  final m = RegExp(r'#([A-Za-z\u00c0-\u024f][\w\u00c0-\u024f-]*)').firstMatch(text);
  return m?.group(1);
}

/// Text with `#tags` removed, so they never reach the evaluator.
String stripHashTags(String text) =>
    text.replaceAll(RegExp(r'(^|\s)#[A-Za-z\u00c0-\u024f][\w\u00c0-\u024f-]*'), ' ').trim();

bool hasIncomeKeyword(String text) {
  final words = wordsOf(text);
  if (words.isEmpty) return false;
  return incomeKeywords.any((k) => _containsPhrase(words, k));
}

/// "25 taxi", "40 gasolina": a known service/expense word (not a countable
/// grocery item and not a plural like "3 empanadas") makes a leading number
/// read as money instead of a quantity.
bool hasExpenseKeyword(String text) {
  final words = wordsOf(text);
  final category = _keywordCategory(words);
  if (category == null || category.id == 'groceries') return false;
  final first = words.split(' ').firstWhere((w) => w.isNotEmpty, orElse: () => '');
  return !(first.length > 3 && first.endsWith('s'));
}

ExpenseCategory? _keywordCategory(String words) => _keywordMatch(words)?.category;

/// The longest built-in keyword found in [words] and its category.
({ExpenseCategory category, String keyword})? _keywordMatch(String words) {
  if (words.isEmpty) return null;
  ({ExpenseCategory category, String keyword})? best;
  var bestLen = 0;
  for (final c in expenseCategories) {
    for (final k in c.keywords) {
      if (k.length > bestLen && _containsPhrase(words, k)) {
        best = (category: c, keyword: _fold(k));
        bestLen = k.length;
      }
    }
  }
  return best;
}

/// Category of a note line. `overrides` maps a folded keyword the user
/// corrected to a category id; it is checked before the built-in lists.
ExpenseCategory categorize(String text, {bool income = false, Map<String, String> overrides = const {}}) {
  final tag = hashTagOf(text);
  if (tag != null) {
    final known = _byName[_fold(tag)];
    if (known != null) return known;
    final name = tag[0].toUpperCase() + tag.substring(1);
    return ExpenseCategory('tag:${_fold(tag)}', name, name, '🏷️', const []);
  }
  if (income) return incomeCategory;
  final words = wordsOf(text);
  final learned = _learnedKey(words, overrides);
  if (learned != null) return categoryById(overrides[learned]!);
  return _keywordCategory(words) ?? otherCategory;
}

/// The longest corrected word or phrase found in a line, so "uber eats" wins
/// over "uber" no matter which one was corrected first.
String? _learnedKey(String words, Map<String, String> overrides) {
  String? best;
  for (final key in overrides.keys) {
    if (key.length > (best?.length ?? 0) && _containsPhrase(words, key)) best = key;
  }
  return best;
}

/// Verbs that say money was spent, not on what ("pagué uber 12").
const Set<String> _spendingVerbs = {
  'pague', 'pago', 'pagar', 'gaste', 'gasto', 'compre', 'compra', 'comprar', 'costo', 'cuesta', 'di',
  'fui', 'ayer', 'hoy', 'paid', 'pay', 'bought', 'buy', 'spent', 'cost', 'yesterday', 'today',
};

/// What to remember when the user corrects the category of a line: the word
/// already corrected, the known word that decided the category, or the first
/// one that says what the expense was ("pagué al carpintero 80" →
/// "carpintero").
String? categoryKeyFor(String text, {Map<String, String> overrides = const {}}) {
  final folded = wordsOf(text);
  final known = _learnedKey(folded, overrides) ?? _keywordMatch(folded)?.keyword;
  if (known != null) return known;
  final words = folded.split(' ').where((w) => w.isNotEmpty && !RegExp(r'^\d').hasMatch(w));
  const skip = {'de', 'del', 'la', 'el', 'en', 'con', 'para', 'por', 'y', 'a', 'al', 'un', 'una', 'the', 'of', 'for'};
  for (final w in words) {
    if (!skip.contains(w) && !_spendingVerbs.contains(w) && w.length > 1) return w;
  }
  return null;
}
