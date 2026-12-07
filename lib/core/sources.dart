class LinkSource {
  final String id;
  final String label;
  final String? color;
  final String? textColor;
  final bool adaptive;
  const LinkSource(this.id, this.label, {this.color, this.textColor, this.adaptive = false});
}

const LinkSource webSource = LinkSource('web', 'Web');

const List<LinkSource> _sourceDefs = [
  LinkSource('instagram', 'Instagram', color: '#E1306C'),
  LinkSource('youtube', 'YouTube', color: '#FF0000'),
  LinkSource('tiktok', 'TikTok', color: '#010101'),
  LinkSource('x', 'X', color: '#000000'),
  LinkSource('threads', 'Threads', adaptive: true),
  LinkSource('facebook', 'Facebook', color: '#1877F2'),
  LinkSource('whatsapp', 'WhatsApp', color: '#128C7E'),
  LinkSource('linkedin', 'LinkedIn', color: '#0A66C2'),
  LinkSource('pinterest', 'Pinterest', color: '#E60023'),
  LinkSource('reddit', 'Reddit', color: '#FF4500'),
  LinkSource('github', 'GitHub', color: '#24292F'),
  LinkSource('spotify', 'Spotify', color: '#1DB954', textColor: '#08130B'),
  LinkSource('amazon', 'Amazon', color: '#FF9900', textColor: '#111111'),
  LinkSource('mercadolibre', 'MercadoLibre', color: '#FFE600', textColor: '#333333'),
];

const Map<String, List<String>> _domains = {
  'instagram': ['instagram.com'],
  'youtube': ['youtube.com', 'youtu.be'],
  'tiktok': ['tiktok.com'],
  'x': ['x.com', 'twitter.com', 't.co'],
  'threads': ['threads.net'],
  'facebook': ['facebook.com', 'fb.com', 'fb.watch'],
  'whatsapp': ['wa.me', 'whatsapp.com'],
  'linkedin': ['linkedin.com'],
  'pinterest': ['pinterest.com'],
  'reddit': ['reddit.com', 'redd.it'],
  'github': ['github.com'],
  'spotify': ['spotify.com'],
  'amazon': ['amazon.com'],
  'mercadolibre': ['mercadolibre.com'],
};

const Map<String, List<String>> _prefixes = {
  'amazon': ['amazon.'],
  'mercadolibre': ['mercadolibre.', 'mercadolivre.'],
};

LinkSource sourceOf(String rawDomain) {
  final domain = rawDomain.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (domain.isEmpty) return webSource;
  for (final source in _sourceDefs) {
    final domains = _domains[source.id] ?? const [];
    if (domains.any((d) => domain == d || domain.endsWith('.$d'))) return source;
    final prefixes = _prefixes[source.id] ?? const [];
    if (prefixes.any((p) => domain.startsWith(p) || domain.contains('.$p'))) return source;
  }
  return webSource;
}

List<LinkSource> sourceCategories(Iterable<String> domains) {
  final present = domains.map((d) => sourceOf(d).id).toSet();
  final result = <LinkSource>[];
  for (final source in _sourceDefs) {
    if (present.contains(source.id)) result.add(source);
  }
  if (present.contains(webSource.id)) result.add(webSource);
  return result;
}
