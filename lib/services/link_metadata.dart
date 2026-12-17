import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/amount_text.dart';
import '../core/currency.dart';
import '../core/sources.dart';

class LinkMetadata {
  final String title;
  final String domain;
  final String? imageUrl;
  final double? price;
  final String? currency;
  const LinkMetadata({
    required this.title,
    required this.domain,
    this.imageUrl,
    this.price,
    this.currency,
  });
}

String? normalizeUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final withScheme =
      RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(trimmed)
          ? trimmed
          : 'https://$trimmed';
  Uri? parsed;
  try {
    parsed = Uri.parse(withScheme);
  } catch (_) {
    return null;
  }
  if (parsed.scheme != 'http' && parsed.scheme != 'https') return null;
  final host = parsed.host.toLowerCase();
  if (host.isEmpty || !host.contains('.')) return null;
  // Require an alphabetic TLD ("example.com") so clipboard text like "v1.2.3"
  // is never mistaken for a link.
  final tld = host.split('.').last;
  if (!RegExp(r'^[a-z]{2,}$').hasMatch(tld)) return null;

  final tracking = RegExp(r'^(utm_|fbclid$|gclid$|mc_|igshid$)', caseSensitive: false);
  final pairs = <MapEntry<String, String>>[];
  parsed.queryParametersAll.forEach((key, values) {
    if (tracking.hasMatch(key)) return;
    for (final value in values) {
      pairs.add(MapEntry(key, value));
    }
  });
  pairs.sort((a, b) {
    final byKey = a.key.compareTo(b.key);
    return byKey != 0 ? byKey : a.value.compareTo(b.value);
  });
  final query = pairs
      .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');
  final path = parsed.path == '/' ? '' : parsed.path.replaceFirst(RegExp(r'/+$'), '');
  return '${parsed.scheme}://$host$path${query.isNotEmpty ? '?$query' : ''}';
}

String _trimUrlTail(String url) => url.replaceFirst(RegExp(r'[.,;:!?)\]}>»"”’]+$'), '');

/// Finds a link inside arbitrary clipboard text ("Mira esto: https://...").
String? extractUrlFromText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  if (!RegExp(r'\s').hasMatch(text)) {
    final direct = normalizeUrl(_trimUrlTail(text));
    if (direct != null) return direct;
  }
  final scheme = RegExp(r'https?://[^\s<>"”’)\]]+', caseSensitive: false).firstMatch(text);
  if (scheme != null) {
    final found = normalizeUrl(_trimUrlTail(scheme.group(0)!));
    if (found != null) return found;
  }
  final www = RegExp(r'(?:^|[\s(\[{«"“‘])(www\.[^\s<>"”’)\]]+)', caseSensitive: false).firstMatch(text);
  if (www != null) {
    final found = normalizeUrl(_trimUrlTail(www.group(1)!));
    if (found != null) return found;
  }
  if (!RegExp(r'\s').hasMatch(text)) {
    final bare = RegExp(r'^[a-z0-9-]+(?:\.[a-z0-9-]+)+(?::\d+)?(?:[/?#][^\s]*)?$', caseSensitive: false);
    if (bare.hasMatch(text) && RegExp(r'\.[a-z]{2,}(?::\d+|[/?#]|$)', caseSensitive: false).hasMatch(text)) {
      return normalizeUrl(_trimUrlTail(text));
    }
  }
  return null;
}

String domainOf(String normalizedUrl) {
  try {
    return Uri.parse(normalizedUrl).host.toLowerCase();
  } catch (_) {
    return normalizedUrl;
  }
}

String repairMojibake(String input) {
  if (!RegExp('[ÃÂâ]').hasMatch(input)) return input;
  final bytes = <int>[];
  for (var i = 0; i < input.length; i++) {
    bytes.add(input.codeUnitAt(i) & 0xff);
  }
  final out = StringBuffer();
  var i = 0;
  while (i < bytes.length) {
    final b = bytes[i];
    if (b < 0x80) {
      out.writeCharCode(b);
      i += 1;
    } else if (b >= 0xc0 && b < 0xe0 && i + 1 < bytes.length) {
      out.writeCharCode(((b & 0x1f) << 6) | (bytes[i + 1] & 0x3f));
      i += 2;
    } else if (b >= 0xe0 && b < 0xf0 && i + 2 < bytes.length) {
      out.writeCharCode(((b & 0x0f) << 12) | ((bytes[i + 1] & 0x3f) << 6) | (bytes[i + 2] & 0x3f));
      i += 3;
    } else if (b >= 0xf0 && i + 3 < bytes.length) {
      final cp = ((b & 0x07) << 18) |
          ((bytes[i + 1] & 0x3f) << 12) |
          ((bytes[i + 2] & 0x3f) << 6) |
          (bytes[i + 3] & 0x3f);
      out.writeCharCode(cp);
      i += 4;
    } else {
      out.writeCharCode(b);
      i += 1;
    }
  }
  final result = out.toString();
  return RegExp('[ÃÂ]').hasMatch(result) ? input : result;
}

String _fold(String input) => repairMojibake(input)
    .replaceAll(RegExp('[\u0300-\u036f]'), '')
    .toLowerCase();

const Set<String> _genericExact = {
  'facebook',
  'instagram',
  'threads',
  'tiktok',
  'x',
  'twitter',
  'linkedin',
  'pinterest',
  'reddit',
  'youtube',
  'whatsapp',
  'home',
  'untitled',
  'error',
  '403',
  '404',
  '429',
  '500',
};

final RegExp _genericPrefixRe = RegExp(
  r'^\s*(?:log\s?in|log\s?into|sign\s?in|sign\s?into|log\s?in\s?to|inicia(?:r)?\s+sesion|inicie\s+sesion|welcome\s+to|just\s+a\s+moment|attention\s+required|access\s+denied|security\s+check|verificacion\s+de\s+seguridad|are\s+you\s+a\s+robot|checking\s+your\s+browser)\b',
);
final RegExp _loginRe = RegExp(
  r'\b(?:inicia(?:r)?|inicie)\s+sesion\b|\blog\s?in\b|\bsign\s?in\b',
);

bool isGenericTitle(String title) {
  final folded = _fold(title).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (folded.isEmpty) return true;
  if (_genericExact.contains(folded)) return true;
  if (_genericPrefixRe.hasMatch(folded)) return true;
  if (folded.split(RegExp(r'\s+')).length <= 6 && _loginRe.hasMatch(folded)) return true;
  return false;
}

String _titleFallback(String domain) {
  final source = sourceOf(domain);
  if (source.id != 'web') return source.label;
  return domain.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '');
}

String cleanTitle(String? title, String domain) {
  final collapsed = repairMojibake(title ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.isEmpty || isGenericTitle(collapsed)) return _titleFallback(domain);
  if (collapsed.toLowerCase() == domain.toLowerCase()) return _titleFallback(domain);
  return collapsed;
}

const Map<String, LinkMetadata> fixtures = {
  'https://tienda.example.com/zapatillas-running': LinkMetadata(
    title: 'Zapatillas de running en oferta',
    domain: 'tienda.example.com',
    price: 59.9,
    currency: r'$',
  ),
  'https://outdoor.example.com/mochila-viaje': LinkMetadata(
    title: 'Mochila de viaje resistente al agua',
    domain: 'outdoor.example.com',
    price: 34.5,
    currency: r'$',
  ),
  'https://audio.example.com/auriculares-pro': LinkMetadata(
    title: 'Auriculares inalámbricos con cancelación de ruido',
    domain: 'audio.example.com',
    price: 42.0,
    currency: r'$',
  ),
  'https://blog.example.com/como-ahorrar-dinero': LinkMetadata(
    title: 'Cómo ahorrar dinero cada mes sin sufrir',
    domain: 'blog.example.com',
  ),
  'https://recetas.example.com/pasta-cremosa': LinkMetadata(
    title: 'Receta de pasta cremosa en 20 minutos',
    domain: 'recetas.example.com',
  ),
  'https://vuelos.example.com/madrid-lima': LinkMetadata(
    title: 'Vuelos Madrid - Lima directos',
    domain: 'vuelos.example.com',
  ),
  'https://cursos.example.com/tutorial-flutter': LinkMetadata(
    title: 'Tutorial de Flutter para principiantes',
    domain: 'cursos.example.com',
  ),
};

const Map<String, String> _namedEntities = {
  'amp': '&',
  'quot': '"',
  'apos': "'",
  'lt': '<',
  'gt': '>',
  'nbsp': ' ',
  'hellip': '…',
  'mdash': '—',
  'ndash': '–',
  'lsquo': '‘',
  'rsquo': '’',
  'ldquo': '“',
  'rdquo': '”',
  'aacute': 'á',
  'eacute': 'é',
  'iacute': 'í',
  'oacute': 'ó',
  'uacute': 'ú',
  'ntilde': 'ñ',
  'Aacute': 'Á',
  'Eacute': 'É',
  'Iacute': 'Í',
  'Oacute': 'Ó',
  'Uacute': 'Ú',
  'Ntilde': 'Ñ',
};

String _decodeEntities(String s) {
  var out = s
      .replaceAllMapped(RegExp(r'&#x([0-9a-f]+);', caseSensitive: false), (m) {
    final v = int.tryParse(m.group(1)!, radix: 16);
    return v == null ? m.group(0)! : String.fromCharCode(v);
  }).replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final v = int.tryParse(m.group(1)!);
    return v == null ? m.group(0)! : String.fromCharCode(v);
  });
  out = out.replaceAllMapped(RegExp(r'&([a-z]+);', caseSensitive: false), (m) {
    final name = m.group(1)!;
    return _namedEntities[name] ?? _namedEntities[name.toLowerCase()] ?? m.group(0)!;
  });
  return out;
}

String? _metaContent(String html, String property) {
  final patterns = [
    RegExp('<meta[^>]+property=["\']${RegExp.escape(property)}["\'][^>]+content=["\']([^"\']+)["\']', caseSensitive: false),
    RegExp('<meta[^>]+content=["\']([^"\']+)["\'][^>]+property=["\']${RegExp.escape(property)}["\']', caseSensitive: false),
    RegExp('<meta[^>]+name=["\']${RegExp.escape(property)}["\'][^>]+content=["\']([^"\']+)["\']', caseSensitive: false),
  ];
  for (final re in patterns) {
    final m = re.firstMatch(html);
    if (m != null && m.group(1) != null) return _decodeEntities(m.group(1)!.trim());
  }
  return null;
}

String? _pageTitle(String html) {
  final m = RegExp(r'<title[^>]*>([^<]+)</title>', caseSensitive: false).firstMatch(html);
  return m == null ? null : _decodeEntities(m.group(1)!.trim());
}

double? parsePriceString(String raw) => parseLocalizedAmount(raw);

String? parseCurrencyCode(String jsonText) {
  final match = RegExp(r'"priceCurrency"\s*:\s*"([A-Za-z]{3})"').firstMatch(jsonText);
  return match?.group(1)?.toUpperCase();
}

const String _priceSymbolSrc = r'[$€£¥₹₩₽₺₪฿₫₱﷼]|US\$|MX\$|CA\$|AU\$|NZ\$|HK\$|SG\$|C\$|A\$|R\$';
final RegExp _priceSymbolRe = RegExp('^(?:$_priceSymbolSrc)+\$', caseSensitive: false);

String _amazonCurrency(String symbolRaw) {
  final s = symbolRaw.trim();
  final prefixed = RegExp(r'^([A-Za-z]{2})\$$').firstMatch(s);
  if (prefixed != null) {
    const codes = {
      'US': 'USD',
      'MX': 'MXN',
      'CA': 'CAD',
      'AU': 'AUD',
      'NZ': 'NZD',
      'HK': 'HKD',
      'SG': 'SGD',
    };
    final code = codes[prefixed.group(1)!.toUpperCase()];
    if (code != null) return code;
  }
  return symbolToCode(s) ?? r'$';
}

({double price, String currency})? parseAmazonPrice(String html) {
  final offscreen = RegExp(
    r'<span[^>]*class="[^"]*\ba-offscreen\b[^"]*"[^>]*>\s*([^<>]{1,40}?)\s*</span>',
    caseSensitive: false,
  ).allMatches(html);
  for (final tag in offscreen) {
    final content = tag.group(0)!
        .replaceFirst(RegExp(r'^<span[^>]*>', caseSensitive: false), '')
        .replaceFirst(RegExp(r'</span>$', caseSensitive: false), '')
        .trim();
    if (!RegExp(r'\d').hasMatch(content)) continue;
    final symbol = content.replaceAll(RegExp(r'[\d\s.,]'), '');
    if (!_priceSymbolRe.hasMatch(symbol)) continue;
    final price = parsePriceString(content);
    if (price == null) continue;
    return (price: (price * 100).round() / 100, currency: _amazonCurrency(symbol));
  }
  final wholeMatch = RegExp(r'a-price-whole">([\d.,]+)<').firstMatch(html);
  if (wholeMatch == null) return null;
  final symbolMatch = RegExp(r'a-price-symbol">([^<>]{0,6})<').firstMatch(html);
  final fractionMatch = RegExp(r'a-price-fraction">(\d+)<').firstMatch(html);
  final raw = '${wholeMatch.group(1)}${fractionMatch != null ? '.${fractionMatch.group(1)}' : ''}';
  final price = parsePriceString(raw);
  if (price == null) return null;
  final symbol = (symbolMatch?.group(1) ?? '').trim();
  return (price: (price * 100).round() / 100, currency: symbol.isEmpty ? r'$' : _amazonCurrency(symbol));
}

double? findOfferPrice(dynamic node) {
  if (node == null) return null;
  if (node is List) {
    for (final item in node) {
      final found = findOfferPrice(item);
      if (found != null) return found;
    }
    return null;
  }
  if (node is! Map) return null;
  final record = Map<String, dynamic>.from(node);
  final rawTypes = record['@type'];
  final types = (rawTypes is List ? rawTypes : [rawTypes])
      .whereType<String>()
      .map((t) => t.toLowerCase())
      .toList();
  final isOffer = types.any((t) => t == 'offer' || t.endsWith('/offer'));
  final isAggregate = types.any((t) => t == 'aggregateoffer' || t.endsWith('/aggregateoffer'));

  if (isOffer && record['price'] != null) {
    final parsed = parsePriceString(record['price'].toString());
    if (parsed != null) return parsed;
  }
  if (isAggregate) {
    final low = record['lowPrice'] ?? record['lowprice'];
    if (low != null) {
      final parsed = parsePriceString(low.toString());
      if (parsed != null) return parsed;
    }
    final high = record['highPrice'] ?? record['highprice'];
    if (high != null) {
      final parsed = parsePriceString(high.toString());
      if (parsed != null) return parsed;
    }
  }
  final spec = record['priceSpecification'];
  if (spec is Map && spec['price'] != null) {
    final parsed = parsePriceString(spec['price'].toString());
    if (parsed != null) return parsed;
  }
  for (final key in ['offers', 'makesOffer', 'hasOffer', '@graph', 'mainEntity', 'itemListElement', 'about']) {
    if (record.containsKey(key)) {
      final found = findOfferPrice(record[key]);
      if (found != null) return found;
    }
  }
  for (final value in record.values) {
    if (value is Map || value is List) {
      final found = findOfferPrice(value);
      if (found != null) return found;
    }
  }
  return null;
}

const String _defaultUa =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1 Notelink/1.0';

const List<({List<String> domains, String ua})> _crawlerUas = [
  (
    domains: ['facebook.com', 'fb.com', 'fb.watch', 'threads.net', 'instagram.com'],
    ua: 'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)',
  ),
  (
    domains: ['x.com', 'twitter.com', 't.co'],
    ua: 'Twitterbot/1.0',
  ),
  (
    domains: ['linkedin.com'],
    ua: 'LinkedInBot/1.0 (compatible; Mozilla/5.0; +https://www.linkedin.com)',
  ),
  (
    domains: ['whatsapp.com', 'wa.me'],
    ua: 'WhatsApp/2.23.20.0',
  ),
];

List<String> _userAgentsFor(String domain) {
  for (final entry in _crawlerUas) {
    if (entry.domains.any((d) => domain == d || domain.endsWith('.$d'))) {
      return [entry.ua, _defaultUa];
    }
  }
  return [_defaultUa];
}

class _ParsedMetadata {
  String? title;
  String? imageUrl;
  double? price;
  String? currency;
}

_ParsedMetadata _parseMetadata(String html) {
  final parsed = _ParsedMetadata();
  parsed.title = _metaContent(html, 'og:title') ??
      _metaContent(html, 'twitter:title') ??
      _pageTitle(html);
  parsed.imageUrl = _metaContent(html, 'og:image') ?? _metaContent(html, 'twitter:image');

  final priceMatch = RegExp(r'''itemprop=["']price["'][^>]+content=["']([^"']+)["']''', caseSensitive: false)
          .firstMatch(html) ??
      RegExp(r'''content=["']([^"']+)["'][^>]+itemprop=["']price["']''', caseSensitive: false).firstMatch(html);
  if (priceMatch != null) {
    final price = parsePriceString(priceMatch.group(1)!);
    if (price != null) {
      parsed.price = price;
      parsed.currency =
          RegExp(r'''itemprop=["']priceCurrency["'][^>]+content=["']([A-Z]{3})["']''').firstMatch(html)?.group(1) ??
              RegExp(r'''content=["']([A-Z]{3})["'][^>]+itemprop=["']priceCurrency["']''').firstMatch(html)?.group(1) ??
              r'$';
    }
  }

  final scripts = RegExp(
    r'''<script[^>]+type=["']application/ld\+json["'][^>]*>([\s\S]*?)<\/script>''',
    caseSensitive: false,
  ).allMatches(html);
  for (final tag in scripts) {
    final jsonText = tag.group(1)!;
    try {
      final data = jsonDecode(jsonText);
      final found = findOfferPrice(data);
      if (found != null) {
        parsed.price = (found * 100).round() / 100;
        parsed.currency = parseCurrencyCode(jsonText) ?? parsed.currency ?? r'$';
        break;
      }
    } catch (_) {
      // Ignore malformed JSON-LD blocks.
    }
  }

  if (parsed.price == null) {
    final amazon = parseAmazonPrice(html);
    if (amazon != null) {
      parsed.price = amazon.price;
      parsed.currency = amazon.currency;
    }
  }
  if (parsed.price == null) {
    final metaPrice = _metaContent(html, 'product:price:amount') ??
        _metaContent(html, 'og:price:amount') ??
        _metaContent(html, 'og:price:standard_amount');
    if (metaPrice != null) {
      final price = parsePriceString(metaPrice);
      if (price != null) {
        parsed.price = price;
        parsed.currency = _metaContent(html, 'product:price:currency') ??
            _metaContent(html, 'og:price:currency') ??
            parsed.currency ??
            r'$';
      }
    }
  }
  if (parsed.price == null) {
    // Last resort for stores that embed the price only in inline scripts
    // (e.g. `"price": 59900` or `"salePrice":"59.900"`).
    final embedded = RegExp(
      r'"(?:salePrice|currentPrice|productPrice|price)"\s*:\s*"?(\d[\d.,]{0,15})"?',
      caseSensitive: false,
    ).firstMatch(html);
    if (embedded != null) {
      final price = parsePriceString(embedded.group(1)!);
      if (price != null && price > 0) {
        parsed.price = (price * 100).round() / 100;
        parsed.currency = parseCurrencyCode(html) ?? parsed.currency ?? r'$';
      }
    }
  }
  return parsed;
}

Future<String> _fetchHtml(String url, String ua) async {
  final response = await http
      .get(
        Uri.parse(url),
        headers: {
          'User-Agent': ua,
          'Accept-Language': 'es-ES,es;q=0.9,en;q=0.8',
          'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      )
      .timeout(const Duration(seconds: 8));
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('HTTP ${response.statusCode}');
  }
  try {
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  } catch (_) {
    return response.body;
  }
}

Future<LinkMetadata> resolveLinkMetadata(String url) async {
  final normalized = normalizeUrl(url);
  final domain = normalized != null ? domainOf(normalized) : url.trim();
  if (normalized != null && fixtures.containsKey(normalized)) return fixtures[normalized]!;
  try {
    _ParsedMetadata? best;
    Object? lastError;
    for (final ua in _userAgentsFor(domain)) {
      try {
        final html = await _fetchHtml(normalized ?? url, ua);
        final parsed = _parseMetadata(html);
        if (parsed.title != null && !isGenericTitle(parsed.title!)) {
          best = parsed;
          break;
        }
        best ??= parsed;
      } catch (error) {
        lastError = error;
      }
    }
    if (best == null) throw lastError ?? Exception('fetch failed');
    return LinkMetadata(
      title: cleanTitle(best.title, domain),
      domain: domain,
      imageUrl: best.imageUrl,
      price: best.price,
      currency: best.currency,
    );
  } catch (_) {
    return LinkMetadata(title: cleanTitle(null, domain), domain: domain);
  }
}
