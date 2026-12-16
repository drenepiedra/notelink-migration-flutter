import 'evaluator.dart';
import 'models.dart';
import 'note_calc.dart';

/// One row of the image card that is shared (a whole note or a single line).
class ShareLineData {
  final int? number;
  final String text;
  final String? value;

  /// Bold text (Total lines, section headers, summary lines).
  final bool bold;

  /// Text painted green (aggregate income line).
  final bool incomeText;

  /// Value painted green (income lines and aggregate income).
  final bool incomeValue;

  /// Aggregate balance line: purple/dimmed text and value.
  final bool balance;

  /// Total value painted with the main text color and bold.
  final bool strongValue;

  /// Negative total: value painted with the danger color.
  final bool negative;

  /// Comment line (`// ...`): muted text.
  final bool muted;

  const ShareLineData({
    this.number,
    required this.text,
    this.value,
    this.bold = false,
    this.incomeText = false,
    this.incomeValue = false,
    this.balance = false,
    this.strongValue = false,
    this.negative = false,
    this.muted = false,
  });

  factory ShareLineData.fromCalc({
    required int number,
    required String text,
    required String? value,
    required bool total,
    required bool totalRef,
    required bool income,
    required String? aggregate,
    required bool negative,
    required bool comment,
    required bool section,
  }) {
    final aggregateIncome = aggregate == 'income';
    final aggregateBalance = aggregate == 'balance';
    final trimmed = text.trim();
    return ShareLineData(
      number: number,
      text: trimmed.isEmpty ? text : trimmed,
      value: value,
      bold: total || totalRef || section || aggregateIncome || aggregateBalance,
      incomeText: aggregateIncome,
      incomeValue: income || aggregateIncome,
      balance: aggregateBalance,
      strongValue: (total || totalRef) && !aggregateIncome && !aggregateBalance,
      negative: negative && !aggregateIncome && !aggregateBalance,
      muted: comment,
    );
  }
}

bool _isTotalRef(String text) =>
    !isTotalLine(text) && RegExp(r'\btotal\b', caseSensitive: false).hasMatch(text);

String noteShareTitle(Note note, String untitled) {
  final name = note.name.trim();
  return name.isEmpty ? untitled : name;
}

/// Lines shown in the whole-note share card: everything after the title line,
/// numbered like in the editor, skipping empty/hidden lines.
List<ShareLineData> buildNoteShareLines({
  required Note note,
  required NoteCalc calc,
  required Map<String, SavedLink> linksById,
  required bool showCents,
}) {
  final hidden = hiddenLineIds(note.lines);
  final result = <ShareLineData>[];
  for (var i = 1; i < note.lines.length; i++) {
    final line = note.lines[i];
    if (hidden.contains(line.id)) continue;
    if (line.kind == LineKind.link) {
      final link = linksById[line.linkId];
      if (link == null) continue;
      result.add(
        ShareLineData(
          number: i + 1,
          text: link.title,
          value: link.price != null ? formatCurrency(link.price!, link.currency, showCents) : null,
        ),
      );
      continue;
    }
    final text = line.text.trim();
    if (text.isEmpty) continue;
    final display = lineDisplay(calc, i, showCents);
    final value = calc.values[i];
    final total = calc.isTotal[i];
    result.add(
      ShareLineData.fromCalc(
        number: i + 1,
        text: line.text,
        value: display.value,
        total: total,
        totalRef: _isTotalRef(line.text),
        income: calc.isIncome[i],
        aggregate: calc.aggregateKind[i],
        negative: total && value != null && value < 0,
        comment: isCommentLine(line.text),
        section: isSectionHeader(line.text),
      ),
    );
  }
  return result;
}
