import 'dart:math';

enum LineKind { text, link }

class NoteLine {
  String id;
  LineKind kind;
  String text;
  String? linkId;
  bool pinned;
  bool collapsed;

  /// When the line was first written (ms since epoch). Used to place the
  /// expense in a day/month; a date written in the text wins over it.
  int? createdAt;

  NoteLine({
    required this.id,
    required this.kind,
    this.text = '',
    this.linkId,
    this.pinned = false,
    this.collapsed = false,
    this.createdAt,
  });

  bool get isText => kind == LineKind.text;

  NoteLine copy() => NoteLine(
        id: id,
        kind: kind,
        text: text,
        linkId: linkId,
        pinned: pinned,
        collapsed: collapsed,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind == LineKind.text ? 'text' : 'link',
        if (kind == LineKind.text) 'text': text,
        if (linkId != null) 'linkId': linkId,
        if (pinned) 'pinned': true,
        if (collapsed) 'collapsed': true,
        if (createdAt != null) 'createdAt': createdAt,
      };

  factory NoteLine.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'] == 'link' ? LineKind.link : LineKind.text;
    return NoteLine(
      id: (json['id'] ?? _uid('line')).toString(),
      kind: kind,
      text: (json['text'] ?? '').toString(),
      linkId: json['linkId']?.toString(),
      pinned: json['pinned'] == true,
      collapsed: json['collapsed'] == true,
      createdAt: (json['createdAt'] as num?)?.toInt(),
    );
  }
}

class Note {
  String id;
  String name;
  List<NoteLine> lines;
  int createdAt;
  String? folderId;

  Note({
    required this.id,
    required this.name,
    required this.lines,
    required this.createdAt,
    this.folderId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lines': lines.map((l) => l.toJson()).toList(),
        'createdAt': createdAt,
        if (folderId != null) 'folderId': folderId,
      };

  factory Note.fromJson(Map<String, dynamic> json) {
    final rawLines = (json['lines'] as List?) ?? const [];
    final lines = rawLines
        .whereType<Map>()
        .map((l) => NoteLine.fromJson(Map<String, dynamic>.from(l)))
        .toList();
    if (lines.isEmpty) {
      lines.add(NoteLine(id: _uid('line'), kind: LineKind.text));
    }
    return Note(
      id: (json['id'] ?? _uid('note')).toString(),
      name: (json['name'] ?? '').toString(),
      lines: lines,
      createdAt: (json['createdAt'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      folderId: json['folderId']?.toString(),
    );
  }
}

class Folder {
  String id;
  String name;
  int createdAt;

  Folder({required this.id, required this.name, required this.createdAt});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'createdAt': createdAt};
  factory Folder.fromJson(Map<String, dynamic> json) => Folder(
        id: (json['id'] ?? _uid('folder')).toString(),
        name: (json['name'] ?? '').toString(),
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class TrashNote {
  Note note;
  int deletedAt;
  int? index;

  TrashNote({required this.note, required this.deletedAt, this.index});

  Map<String, dynamic> toJson() => {
        'note': note.toJson(),
        'deletedAt': deletedAt,
        if (index != null) 'index': index,
      };

  factory TrashNote.fromJson(Map<String, dynamic> json) => TrashNote(
        note: Note.fromJson(Map<String, dynamic>.from(json['note'] as Map)),
        deletedAt: (json['deletedAt'] as num?)?.toInt() ?? 0,
        index: (json['index'] as num?)?.toInt(),
      );
}

class SavedLink {
  String id;
  String url;
  String normalizedUrl;
  String title;
  String domain;
  String? imageUrl;
  double? price;
  String? currency;
  bool pinned;
  String tint;
  int createdAt;

  SavedLink({
    required this.id,
    required this.url,
    required this.normalizedUrl,
    required this.title,
    required this.domain,
    this.imageUrl,
    this.price,
    this.currency,
    this.pinned = false,
    required this.tint,
    required this.createdAt,
  });

  SavedLink copy() => SavedLink(
        id: id,
        url: url,
        normalizedUrl: normalizedUrl,
        title: title,
        domain: domain,
        imageUrl: imageUrl,
        price: price,
        currency: currency,
        pinned: pinned,
        tint: tint,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'normalizedUrl': normalizedUrl,
        'title': title,
        'domain': domain,
        if (imageUrl != null) 'imageUrl': imageUrl,
        if (price != null) 'price': price,
        if (currency != null) 'currency': currency,
        if (pinned) 'pinned': true,
        'tint': tint,
        'createdAt': createdAt,
      };

  factory SavedLink.fromJson(Map<String, dynamic> json) => SavedLink(
        id: (json['id'] ?? _uid('link')).toString(),
        url: (json['url'] ?? '').toString(),
        normalizedUrl: (json['normalizedUrl'] ?? json['url'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        domain: (json['domain'] ?? '').toString(),
        imageUrl: json['imageUrl']?.toString(),
        price: (json['price'] as num?)?.toDouble(),
        currency: json['currency']?.toString(),
        pinned: json['pinned'] == true,
        tint: (json['tint'] ?? '#DDEBE5').toString(),
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class Debt {
  String id;
  String person;
  String note;
  double amount;
  String direction; // owed | owing
  String? currency;
  bool settled;
  int createdAt;

  Debt({
    required this.id,
    required this.person,
    required this.note,
    required this.amount,
    required this.direction,
    this.currency,
    this.settled = false,
    required this.createdAt,
  });

  bool get isOwed => direction == 'owed';

  Map<String, dynamic> toJson() => {
        'id': id,
        'person': person,
        'note': note,
        'amount': amount,
        'direction': direction,
        'currency': currency,
        'settled': settled,
        'createdAt': createdAt,
      };

  factory Debt.fromJson(Map<String, dynamic> json) => Debt(
        id: (json['id'] ?? _uid('debt')).toString(),
        person: (json['person'] ?? '').toString(),
        note: (json['note'] ?? '').toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        direction: json['direction'] == 'owing' ? 'owing' : 'owed',
        currency: json['currency']?.toString(),
        settled: json['settled'] == true,
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class CalendarEntry {
  String id;
  String date; // YYYY-MM-DD
  String kind; // expense | income
  double amount;
  String label;
  String time; // HH:MM
  bool notify;
  String? serviceId;
  String? recurrence; // monthly
  int createdAt;

  CalendarEntry({
    required this.id,
    required this.date,
    required this.kind,
    required this.amount,
    required this.label,
    required this.time,
    required this.notify,
    this.serviceId,
    this.recurrence,
    required this.createdAt,
  });

  CalendarEntry copyWith({
    String? date,
    String? kind,
    double? amount,
    String? label,
    String? time,
    bool? notify,
    String? serviceId,
    String? recurrence,
  }) =>
      CalendarEntry(
        id: id,
        date: date ?? this.date,
        kind: kind ?? this.kind,
        amount: amount ?? this.amount,
        label: label ?? this.label,
        time: time ?? this.time,
        notify: notify ?? this.notify,
        serviceId: serviceId ?? this.serviceId,
        recurrence: recurrence ?? this.recurrence,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'kind': kind,
        'amount': amount,
        'label': label,
        'time': time,
        'notify': notify,
        if (serviceId != null) 'serviceId': serviceId,
        if (recurrence != null) 'recurrence': recurrence,
        'createdAt': createdAt,
      };

  factory CalendarEntry.fromJson(Map<String, dynamic> json) => CalendarEntry(
        id: (json['id'] ?? _uid('entry')).toString(),
        date: (json['date'] ?? '').toString(),
        kind: json['kind'] == 'income' ? 'income' : 'expense',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        label: (json['label'] ?? '').toString(),
        time: (json['time'] ?? '09:00').toString(),
        notify: json['notify'] == true,
        serviceId: json['serviceId']?.toString(),
        recurrence: json['recurrence']?.toString(),
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

const thumbTints = <String>[
  '#F6E3D3',
  '#DDEBE5',
  '#DCE4F3',
  '#F3EBC9',
  '#EADDF0',
  '#D9EEF0',
];

String _uid(String prefix) {
  final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final rnd = Random().nextInt(0xFFFFFF).toRadixString(36).padLeft(4, '0');
  return '${prefix}_${ts}_$rnd';
}

String uid(String prefix) => _uid(prefix);

String tintFor(String seed) {
  var hash = 0;
  for (final code in seed.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return thumbTints[hash % thumbTints.length];
}
