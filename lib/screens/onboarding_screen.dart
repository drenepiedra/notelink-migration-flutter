import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/categories.dart';
import '../core/currency.dart';
import '../core/evaluator.dart';
import '../core/expense_summary.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/platform.dart';
import '../core/store.dart';
import '../services/backup_service.dart';
import '../services/notifications.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/desktop_page.dart';
import '../widgets/expense_sheets.dart';
import '../widgets/settings_sheet.dart';
import 'receipt_scanner_screen.dart';
import 'summary_screen.dart' show categoryColor;

/// First run: the user learns the app by writing a real expense, which is
/// kept as their first note.
///
/// With [replay] (opened from Settings) nothing existing is touched: a new
/// note is added only when the user writes something.
class OnboardingScreen extends StatefulWidget {
  final bool replay;
  const OnboardingScreen({super.key, this.replay = false});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Draft {
  final String id = uid('line');
  final TextEditingController controller;
  final FocusNode focus = FocusNode();
  _Draft([String text = '']) : controller = TextEditingController(text: text);

  String get text => controller.text.trim();

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _steps = 4;
  static const int _maxDrafts = 12;

  /// 0 is the welcome screen, 1 to [_steps] the numbered steps.
  int _step = 0;
  bool _busy = false;
  final List<_Draft> _drafts = [_Draft()];
  String? _noteId;

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _go(int step) {
    HapticFeedback.selectionClick();
    if (_step == 1) _saveDrafts();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = step);
    if (step == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _step == 1) _drafts.last.focus.requestFocus();
      });
    }
  }

  String _monthTitle(AppStore store) {
    final month = DateFormat.MMMM(store.language).format(DateTime.now());
    return month[0].toUpperCase() + month.substring(1);
  }

  /// Keeps what was written as a real note, so leaving at any point (or
  /// opening the scanner) never loses it.
  void _saveDrafts() {
    for (final draft in [..._drafts]) {
      _split(draft);
    }
    final store = context.read<AppStore>();
    _noteId = store.saveOnboardingNote(
      noteId: _noteId,
      title: _monthTitle(store),
      lines: {for (final d in _drafts) d.id: d.text},
      replaceExample: !widget.replay,
    );
  }

  void _finish() {
    HapticFeedback.mediumImpact();
    _saveDrafts();
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<AppStore>().finishOnboarding(noteId: _noteId);
    if (widget.replay) Navigator.of(context).pop();
  }

  /// "almuerzo 12 y taxi 8" becomes two lines, like in the notes.
  bool _split(_Draft draft) {
    final parts = splitExpenseLine(draft.text);
    if (parts == null || parts.length < 2) return false;
    draft.controller.text = parts.first;
    _drafts.insertAll(_drafts.indexOf(draft) + 1, [for (final p in parts.skip(1)) _Draft(p)]);
    return true;
  }

  void _submitDraft(_Draft draft) {
    _split(draft);
    if (_drafts.last.text.isNotEmpty && _drafts.length < _maxDrafts) _drafts.add(_Draft());
    setState(() {});
    _focusLast();
  }

  void _addExample(String text) {
    HapticFeedback.selectionClick();
    if (_drafts.last.text.isEmpty) {
      _drafts.last.controller.text = text;
    } else if (_drafts.length < _maxDrafts) {
      _drafts.add(_Draft(text));
    }
    setState(() {});
    _focusLast();
  }

  void _focusLast() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _step != 1) return;
      final last = _drafts.last;
      last.focus.requestFocus();
      last.controller.selection = TextSelection.collapsed(offset: last.controller.text.length);
    });
  }

  Future<void> _scan() async {
    await Navigator.of(context).push(appRoute<void>(const ReceiptScannerScreen()));
  }

  Future<void> _restore() async {
    if (_busy) return;
    setState(() => _busy = true);
    final store = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    void say(String key) => messenger.showSnackBar(SnackBar(content: Text(store.strings.t(key))));
    try {
      final text = await pickBackupText();
      if (text == null) return;
      // Marks the onboarding as seen, so the notes open right away.
      store.replaceAll(parseBackup(text));
      unawaited(NotificationService.sync(store.calendarEntries, store.strings).catchError((Object _) {}));
      say('backup.imported');
    } on BackupException catch (e) {
      say(switch (e.code) {
        'version' => 'backup.newer',
        'too-large' => 'backup.tooLarge',
        _ => 'backup.invalid',
      });
    } catch (_) {
      say('backup.error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final (Widget body, Widget footer) = switch (_step) {
      0 => (_Welcome(t: t), _welcomeFooter(t, colors)),
      1 => (_firstExpense(store, t, colors), _next(t)),
      2 => (_Paper(t: t), _scanFooter(t)),
      3 => (_MonthDemo(store: store), _next(t)),
      _ => (_Preferences(store: store), _Cta(label: t.t('onboarding.finish'), onPressed: _finish)),
    };
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_step - 1);
      },
      child: Scaffold(
        backgroundColor: colors.bg,
        body: SafeArea(
          child: Column(
            children: [
              if (_step > 0)
                _Header(
                  step: _step,
                  steps: _steps,
                  backLabel: t.t('a11y.back'),
                  skipLabel: t.t('onboarding.skip'),
                  onBack: () => _go(_step - 1),
                  onSkip: _finish,
                )
              else if (widget.replay)
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton44(
                    icon: Icons.close,
                    size: 20,
                    tooltip: t.t('common.close'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: SingleChildScrollView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.only(bottom: 16),
                    child: body,
                  ),
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 16), child: footer),
            ],
          ),
        ),
      ),
    );
  }

  Widget _next(AppStrings t) => _Cta(label: t.t('onboarding.next'), onPressed: () => _go(_step + 1));

  Widget _welcomeFooter(AppStrings t, AppColors colors) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 15, color: colors.textSecondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  t.t(isDesktop ? 'onboarding.privacyDesktop' : 'onboarding.privacy'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 13.5, color: colors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Cta(label: t.t('onboarding.start'), onPressed: () => _go(1)),
          if (!widget.replay)
            TextButton(
              onPressed: _busy ? null : _restore,
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(
                t.t('onboarding.restore'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.accent),
              ),
            ),
        ],
      );

  Widget _scanFooter(AppStrings t) => Row(
        children: [
          Expanded(
            flex: 6,
            child: _Cta(
              label: t.t(isDesktop ? 'onboarding.pickPhoto' : 'onboarding.takePhoto'),
              icon: Icons.photo_camera_outlined,
              secondary: true,
              onPressed: _scan,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(flex: 5, child: _next(t)),
        ],
      );

  Widget _firstExpense(AppStore store, AppStrings t, AppColors colors) {
    final note = _noteOf([for (final d in _drafts) d.controller.text, t.t('keys.total')]);
    final calc = computeNote(note, const {});
    final hasAmount = calc.spent != null;
    final hairline = BorderSide(color: colors.divider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(title: t.t('onboarding.write.title'), body: t.t('onboarding.write.body')),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(border: Border(top: hairline, bottom: hairline)),
          child: Column(
            children: [
              for (final (i, draft) in _drafts.indexed)
                ListenableBuilder(
                  key: ValueKey(draft.id),
                  listenable: draft.focus,
                  builder: (context, _) => _Line(
                    number: i + 1,
                    active: draft.focus.hasFocus,
                    value: lineDisplay(calc, i + 1, store.showCents).value,
                    income: calc.isIncome[i + 1],
                    child: TextField(
                      controller: draft.controller,
                      focusNode: draft.focus,
                      maxLines: 1,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submitDraft(draft),
                      // Enter must not close the keyboard between lines.
                      onEditingComplete: () {},
                      scrollPadding: const EdgeInsets.only(bottom: 130),
                      style: _mono(colors.text),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: i == 0 ? _sample(t, 'lunch') : null,
                        hintStyle: _mono(colors.textSecondary.withValues(alpha: 0.6)),
                      ),
                    ),
                  ),
                ),
              if (hasAmount)
                _Line(
                  number: _drafts.length + 1,
                  text: t.t('keys.total'),
                  value: lineDisplay(calc, _drafts.length + 1, store.showCents).value,
                  total: true,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.t('onboarding.write.also'),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 14, color: colors.textSecondary),
              ),
              const SizedBox(height: 10),
              // Taps here must not take the focus away from the line.
              TextFieldTapRegion(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final key in const ['movies', 'dinner'])
                      _Chip(label: _sample(t, key), onTap: () => _addExample(_sample(t, key))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Example data
// -----------------------------------------------------------------------------

/// Example amounts in the user's own money: 12.50 dollars, 12.500 pesos.
double _scaled(double value) => switch (userCurrency.code) {
      'JPY' => value * 100,
      _ when userCurrency.decimals == 0 => value * 1000,
      _ => value,
    };

String _sample(AppStrings t, String key) {
  const amounts = {'lunch': 12.5, 'movies': 10.0, 'dinner': 60.0, 'rice': 4.5, 'chicken': 12.0, 'coffee': 6.8};
  return t.t('onboarding.samples.$key', {'n': formatAmount(_scaled(amounts[key]!))});
}

/// A throwaway note (the first line is always the title) to run the real
/// calculations on the examples.
Note _noteOf(List<String> texts, {String title = ''}) => Note(
      id: 'onboarding',
      name: title,
      createdAt: 0,
      lines: [
        for (final (i, text) in [title, ...texts].indexed)
          NoteLine(id: 'onboarding-$i', kind: LineKind.text, text: text),
      ],
    );

// -----------------------------------------------------------------------------
// Steps
// -----------------------------------------------------------------------------

class _Welcome extends StatelessWidget {
  final AppStrings t;
  const _Welcome({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/images/app_icon.png', width: 46, height: 46, excludeFromSemantics: true),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'NoteLink',
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 19, color: colors.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(t.t('onboarding.welcome.title'), style: _heading(colors, 36)),
          const SizedBox(height: 12),
          Text(t.t('onboarding.welcome.body'), style: _paragraph(colors, 17)),
          const SizedBox(height: 26),
          _NoteCard(
            texts: [_sample(t, 'lunch'), _sample(t, 'movies'), _sample(t, 'dinner'), t.t('keys.total')],
          ),
        ],
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  final AppStrings t;
  const _Paper({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final title = t.t('onboarding.samples.groceries');
    final items = [_sample(t, 'rice'), _sample(t, 'chicken'), _sample(t, 'coffee')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(title: t.t('onboarding.paper.title'), body: t.t('onboarding.paper.body')),
        const SizedBox(height: 22),
        ExcludeSemantics(
          child: Center(
            child: CustomPaint(
              foregroundPainter: _FramePainter(colors.accent),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Transform.rotate(angle: -0.05, child: _Sheet(lines: [title, ...items])),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Icon(Icons.arrow_downward, size: 24, color: colors.accent),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _NoteCard(title: title, texts: items),
        ),
      ],
    );
  }
}

/// A handwritten list on ruled paper.
class _Sheet extends StatelessWidget {
  final List<String> lines;
  const _Sheet({required this.lines});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 246,
      padding: const EdgeInsets.only(bottom: 8),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFDF4),
        boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            Container(
              padding: const EdgeInsets.fromLTRB(30, 6, 12, 0),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFC9D6EA)))),
              child: Text(
                line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Caveat', fontSize: 28, height: 1.25, color: Color(0xFF2B3A67)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Viewfinder corners around the sheet of paper.
class _FramePainter extends CustomPainter {
  final Color color;
  const _FramePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 24.0;
    const radius = Radius.circular(10);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, arm)
      ..lineTo(0, 10)
      ..arcToPoint(const Offset(10, 0), radius: radius)
      ..lineTo(arm, 0)
      ..moveTo(w - arm, 0)
      ..lineTo(w - 10, 0)
      ..arcToPoint(Offset(w, 10), radius: radius)
      ..lineTo(w, arm)
      ..moveTo(w, h - arm)
      ..lineTo(w, h - 10)
      ..arcToPoint(Offset(w - 10, h), radius: radius)
      ..lineTo(w - arm, h)
      ..moveTo(arm, h)
      ..lineTo(10, h)
      ..arcToPoint(Offset(0, h - 10), radius: radius)
      ..lineTo(0, h - arm);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) => oldDelegate.color != color;
}

class _MonthDemo extends StatelessWidget {
  final AppStore store;
  const _MonthDemo({required this.store});

  static const _example = {'home': 450.0, 'groceries': 45.9, 'food': 32.5, 'fun': 20.0, 'transport': 8.0};
  static const _budgets = [500.0, 1000.0, 1500.0];

  Future<void> _other(BuildContext context) async {
    final value = await showBudgetDialog(
      context,
      title: store.strings.t('money.budget'),
      current: store.monthlyBudget,
    );
    if (value != null) store.setMonthlyBudget(value);
  }

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final total = _example.values.fold<double>(0, (a, b) => a + b);
    String money(double value, {bool cents = true}) =>
        formatCurrency(_scaled(value), null, cents && store.showCents);
    final budget = store.monthlyBudget;
    final isPreset = _budgets.any((b) => _scaled(b) == budget);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(title: t.t('onboarding.month.title'), body: t.t('onboarding.month.body')),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.t('onboarding.month.example').toUpperCase(),
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12,
                  letterSpacing: 0.7,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  money(total),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w700,
                    fontSize: 40,
                    letterSpacing: -1.2,
                    color: colors.accent,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Row(
                  children: [
                    for (final (i, e) in _example.entries.indexed) ...[
                      if (i > 0) const SizedBox(width: 2),
                      Expanded(
                        flex: (e.value * 10).round().clamp(80, 10000),
                        child: Container(height: 9, color: categoryColor(e.key, theme.dark)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (final (i, e) in _example.entries.indexed)
                Container(
                  constraints: const BoxConstraints(minHeight: 38),
                  decoration: BoxDecoration(
                    border: i == 0 ? null : Border(top: BorderSide(color: colors.divider)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: categoryColor(e.key, theme.dark),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          expenseCategories.firstWhere((c) => c.id == e.key).name(store.language),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _mono(colors.text),
                        ),
                      ),
                      Text(
                        '${(e.value / total * 100).round()}%',
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: colors.textSecondary),
                      ),
                      const SizedBox(width: 14),
                      Text(money(e.value), style: _mono(colors.accent)),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              Text.rich(
                TextSpan(
                  text: t.t('money.budget'),
                  children: [
                    TextSpan(
                      text: ' ${t.t('onboarding.month.optional')}',
                      style: TextStyle(fontWeight: FontWeight.w500, color: colors.textSecondary),
                    ),
                  ],
                ),
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final preset in _budgets) ...[
                    Expanded(
                      child: _Option(
                        label: money(preset, cents: false),
                        selected: _scaled(preset) == budget,
                        // A second tap removes the budget.
                        onTap: () => store.setMonthlyBudget(_scaled(preset) == budget ? null : _scaled(preset)),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: _Option(
                      label: budget != null && !isPreset
                          ? formatCurrency(budget, null, false)
                          : t.t('onboarding.month.other'),
                      selected: budget != null && !isPreset,
                      onTap: () => _other(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Preferences extends StatelessWidget {
  final AppStore store;
  const _Preferences({required this.store});

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final theme = store.colorTheme == 'auto' ? (store.darkMode ? 'noche' : 'lila') : store.colorTheme;
    final currency = userCurrency;

    Widget row(String label, Widget child, {bool first = false}) => Container(
          constraints: const BoxConstraints(minHeight: 62),
          decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: colors.divider))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 16, color: colors.text)),
              ),
              const SizedBox(width: 8),
              child,
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(title: t.t('onboarding.prefs.title'), body: t.t('onboarding.prefs.body')),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  for (final (i, palette) in palettes.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeCard(
                        label: t.t(palette.labelKey),
                        preview: palette.colors,
                        selected: palette.id == theme,
                        onTap: () => store.setColorTheme(palette.id),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              row(
                t.t('more.language'),
                _Segments(
                  options: const {'es': 'Español', 'en': 'English'},
                  selected: store.language,
                  onSelect: store.setLanguage,
                ),
                first: true,
              ),
              InkWell(
                onTap: () => showCurrencyPicker(context, store),
                child: row(
                  t.t('money.currency'),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CurrencyFlag(currency.code, width: 22),
                      const SizedBox(width: 8),
                      Text(
                        currency.symbol == currency.code ? currency.code : '${currency.symbol} ${currency.code}',
                        style: _mono(colors.accent),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, size: 19, color: colors.textSecondary),
                    ],
                  ),
                ),
              ),
              row(
                t.t('onboarding.prefs.numbers'),
                _Segments(
                  options: const {'comma': '1.234,56', 'dot': '1,234.56'},
                  selected: store.effectiveDecimalComma ? 'comma' : 'dot',
                  onSelect: store.setNumberFormat,
                  mono: true,
                ),
              ),
              const SizedBox(height: 10),
              Text(t.t('onboarding.prefs.hint'), style: _paragraph(colors, 14)),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Pieces
// -----------------------------------------------------------------------------

TextStyle _mono(Color color) => TextStyle(fontFamily: 'JetBrainsMono', fontSize: 15, color: color);

TextStyle _heading(AppColors colors, double size) => TextStyle(
      fontFamily: 'Manrope',
      fontWeight: FontWeight.w800,
      fontSize: size,
      height: 1.13,
      letterSpacing: -size * 0.03,
      color: colors.text,
    );

TextStyle _paragraph(AppColors colors, double size) =>
    TextStyle(fontFamily: 'Manrope', fontSize: size, height: 1.45, color: colors.textSecondary);

class _Title extends StatelessWidget {
  final String title;
  final String body;
  const _Title({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: _heading(colors, 29)),
          const SizedBox(height: 9),
          Text(body, style: _paragraph(colors, 16)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final int step;
  final int steps;
  final String backLabel;
  final String skipLabel;
  final VoidCallback onBack;
  final VoidCallback onSkip;
  const _Header({
    required this.step,
    required this.steps,
    required this.backLabel,
    required this.skipLabel,
    required this.onBack,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            tooltip: backLabel,
            icon: Icon(Icons.chevron_left, size: 26, color: colors.textSecondary),
          ),
          Expanded(
            child: Semantics(
              label: '$step / $steps',
              child: Row(
                children: [
                  for (var i = 1; i <= steps; i++) ...[
                    if (i > 1) const SizedBox(width: 5),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= step ? colors.accent : colors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: onSkip,
            child: Text(
              skipLabel,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cta extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool secondary;
  final VoidCallback onPressed;
  const _Cta({required this.label, this.icon, this.secondary = false, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final foreground = secondary ? colors.text : onAccent(colors);
    return Material(
      color: secondary ? colors.surface : colors.accent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        // Keeps the keyboard up until the step really changes.
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(14),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 19, color: foreground), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 16, color: foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of a note: number, text (or a field) and amount.
class _Line extends StatelessWidget {
  final int number;
  final String text;
  final Widget? child;
  final String? value;
  final bool active;
  final bool total;
  final bool title;
  final bool income;
  const _Line({
    required this.number,
    this.text = '',
    this.child,
    this.value,
    this.active = false,
    this.total = false,
    this.title = false,
    this.income = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final amount = value;
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      color: active ? colors.activeRow : null,
      padding: const EdgeInsets.only(right: 20),
      child: Row(
        children: [
          Container(
            width: 46,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            child: Text(
              '$number',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 11.5,
                color: colors.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ),
          Expanded(
            child: child ??
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    text,
                    maxLines: 1,
                    style: _mono(colors.text).copyWith(fontWeight: total || title ? FontWeight.w700 : null),
                  ),
                ),
          ),
          if (amount != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: total ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4) : EdgeInsets.zero,
              decoration: total
                  ? BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(6))
                  : null,
              child: Text(
                amount,
                style: _mono(total ? colors.accentSoftText : (income ? colors.income : colors.accent))
                    .copyWith(fontWeight: total ? FontWeight.w700 : null),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small read-only note whose amounts come from the real calculator.
class _NoteCard extends StatelessWidget {
  final String? title;
  final List<String> texts;
  const _NoteCard({this.title, required this.texts});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final showCents = context.read<AppStore>().showCents;
    final calc = computeNote(_noteOf(texts, title: title ?? ''), const {});
    final offset = title == null ? 1 : 2;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.divider),
      ),
      child: Column(
        children: [
          if (title != null) _Line(number: 1, text: title!, title: true),
          for (final (i, text) in texts.indexed)
            _Line(
              number: i + offset,
              text: text,
              value: lineDisplay(calc, i + 1, showCents).value,
              total: calc.isTotal[i + 1],
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Material(
      color: colors.accentSoft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Text(
            label,
            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 13.5, color: colors.accentSoftText),
          ),
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Option({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 46,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? colors.accentSoft : colors.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? colors.accent : Colors.transparent, width: 1.5),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: _mono(selected ? colors.accentSoftText : colors.text)
                  .copyWith(fontSize: 14, fontWeight: selected ? FontWeight.w700 : null),
            ),
          ),
        ),
      ),
    );
  }
}

class _Segments extends StatelessWidget {
  final Map<String, String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  final bool mono;
  const _Segments({required this.options, required this.selected, required this.onSelect, this.mono = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Flexible(
      flex: 3,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(11)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in options.entries)
                Semantics(
                  button: true,
                  selected: entry.key == selected,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelect(entry.key);
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 38),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: entry.key == selected
                          ? BoxDecoration(
                              color: AppTheme.of(context).dark ? colors.border : colors.card,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: const [
                                BoxShadow(color: Color(0x1F000000), blurRadius: 3, offset: Offset(0, 1)),
                              ],
                            )
                          : null,
                      child: Text(
                        entry.value,
                        style: TextStyle(
                          fontFamily: mono ? 'JetBrainsMono' : 'Manrope',
                          fontWeight: mono ? FontWeight.w500 : FontWeight.w600,
                          fontSize: mono ? 13 : 14,
                          color: entry.key == selected ? colors.text : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A theme drawn as a tiny note.
class _ThemeCard extends StatelessWidget {
  final String label;
  final AppColors preview;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeCard({required this.label, required this.preview, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    Widget bar(double width, Color color) => Container(
          width: width,
          height: 5,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        );
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(
          children: [
            Container(
              height: 112,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 15),
              decoration: BoxDecoration(
                color: preview.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: selected ? colors.accent : colors.border, width: selected ? 2.5 : 1),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 58,
                  child: Column(
                    children: [
                      for (final (text, amount) in const [(26.0, 13.0), (18.0, 13.0), (30.0, 13.0), (22.0, 20.0)])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 11),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              bar(text, preview.text.withValues(alpha: 0.55)),
                              bar(amount, preview.accent),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
                color: selected ? colors.text : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
