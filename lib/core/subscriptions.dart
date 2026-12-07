class SubscriptionPreset {
  final String id;
  final String name;
  final String color;
  final String? foreground;
  final String mark;
  const SubscriptionPreset(this.id, this.name, this.color, this.mark, {this.foreground});
}

const List<SubscriptionPreset> subscriptionPresets = [
  SubscriptionPreset('netflix', 'Netflix', '#E50914', 'N'),
  SubscriptionPreset('spotify', 'Spotify', '#1DB954', 'S'),
  SubscriptionPreset('disney', 'Disney+', '#113CCF', 'D+'),
  SubscriptionPreset('max', 'Max', '#5B2CFF', 'M'),
  SubscriptionPreset('prime', 'Prime Video', '#00A8E1', 'P'),
  SubscriptionPreset('appletv', 'Apple TV+', '#111111', 'tv'),
  SubscriptionPreset('youtube', 'YouTube Premium', '#FF0000', 'Y'),
  SubscriptionPreset('hulu', 'Hulu', '#1CE783', 'H', foreground: '#062B1A'),
  SubscriptionPreset('crunchyroll', 'Crunchyroll', '#F47521', 'C'),
  SubscriptionPreset('chatgpt', 'ChatGPT Plus', '#10A37F', 'GPT'),
  SubscriptionPreset('claude', 'Claude Pro', '#D97757', 'C'),
  SubscriptionPreset('icloud', 'iCloud+', '#3693F3', 'iC'),
  SubscriptionPreset('googleone', 'Google One', '#4285F4', 'G'),
  SubscriptionPreset('microsoft365', 'Microsoft 365', '#D83B01', 'M'),
  SubscriptionPreset('adobe', 'Adobe', '#FF0000', 'A'),
  SubscriptionPreset('canva', 'Canva', '#00C4CC', 'C'),
  SubscriptionPreset('figma', 'Figma', '#A259FF', 'F'),
  SubscriptionPreset('notion', 'Notion', '#111111', 'N'),
  SubscriptionPreset('duolingo', 'Duolingo', '#58CC02', 'D'),
  SubscriptionPreset('other', 'Otra', '#6B7280', '+'),
];

SubscriptionPreset? subscriptionPreset(String? id) {
  if (id == null) return null;
  for (final preset in subscriptionPresets) {
    if (preset.id == id) return preset;
  }
  return null;
}
