import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    HapticFeedback.mediumImpact();
    context.read<AppStore>().setHasSeenOnboarding(true);
  }

  void _next(int count) {
    if (_index >= count - 1) {
      _finish();
      return;
    }
    HapticFeedback.selectionClick();
    _controller.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final slides = [
      _Slide(
        title: t.t('onboarding.slide1.title'),
        body: t.t('onboarding.slide1.body'),
        bullets: [t.t('onboarding.slide1.b1'), t.t('onboarding.slide1.b2'), t.t('onboarding.slide1.b3')],
        demo: _NotesDemo(t: t),
      ),
      _Slide(
        title: t.t('onboarding.slide2.title'),
        body: t.t('onboarding.slide2.body'),
        bullets: [t.t('onboarding.slide2.b1'), t.t('onboarding.slide2.b2'), t.t('onboarding.slide2.b3')],
        demo: _LinksDemo(t: t),
      ),
      _Slide(
        title: t.t('onboarding.slide3.title'),
        body: t.t('onboarding.slide3.body'),
        bullets: [t.t('onboarding.slide3.b1'), t.t('onboarding.slide3.b2'), t.t('onboarding.slide3.b3')],
        demo: _CommandsDemo(t: t),
      ),
      _Slide(
        title: t.t('onboarding.slide4.title'),
        body: t.t('onboarding.slide4.body'),
        bullets: [t.t('onboarding.slide4.b1'), t.t('onboarding.slide4.b2'), t.t('onboarding.slide4.b3')],
        demo: _GesturesDemo(t: t),
      ),
      _Slide(
        title: t.t('onboarding.slide5.title'),
        body: t.t('onboarding.slide5.body'),
        bullets: [t.t('onboarding.slide5.b1'), t.t('onboarding.slide5.b2'), t.t('onboarding.slide5.b3')],
        demo: _LineActionsDemo(t: t),
      ),
    ];
    final last = _index == slides.length - 1;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16, top: 4),
                child: TextButton(
                  onPressed: _finish,
                  child: Text(
                    t.t('onboarding.skip'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 14, color: colors.textSecondary),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: slides.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (context, index) {
                  final slide = slides[index];
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight - 16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              slide.demo,
                              const SizedBox(height: 22),
                              Text(
                                slide.title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 24,
                                  letterSpacing: -0.4,
                                  color: colors.text,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                slide.body,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 15,
                                  height: 1.4,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 18),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 330),
                                child: Column(
                                  children: slide.bullets.map(
                                    (bullet) => Padding(
                                      padding: const EdgeInsets.only(bottom: 9),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            margin: const EdgeInsets.only(top: 7),
                                            decoration: BoxDecoration(color: colors.accent, shape: BoxShape.circle),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              bullet,
                                              style: TextStyle(
                                                fontFamily: 'Manrope',
                                                fontSize: 14,
                                                height: 1.35,
                                                color: colors.text,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ).toList(),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 4, 28, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(slides.length, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: active ? 22 : 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: active ? colors.accent : colors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      label: last ? t.t('onboarding.ctaLast') : t.t('onboarding.cta'),
                      icon: last ? Icons.check : Icons.chevron_right,
                      onPressed: () => _next(slides.length),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide {
  final String title;
  final String body;
  final List<String> bullets;
  final Widget demo;
  const _Slide({required this.title, required this.body, required this.bullets, required this.demo});
}

class _DemoFrame extends StatelessWidget {
  final Widget child;
  final bool tall;
  const _DemoFrame({required this.child, this.tall = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      height: tall ? 244 : 214,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.divider, width: 0.7),
      ),
      child: child,
    );
  }
}

class _NotesDemo extends StatelessWidget {
  final AppStrings t;
  const _NotesDemo({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final rows = [
      ('1', t.t('onboarding.demos.note1'), r'$25.60', false, false),
      ('2', t.t('onboarding.demos.note2'), r'$82.50', false, false),
      ('3', t.t('onboarding.demos.note3'), r'$12.00', false, false),
      ('4', t.t('onboarding.demos.exSum'), r'$120.10', true, true),
    ];
    return _DemoFrame(
      child: Container(
        decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: rows.map((row) {
            final total = row.$4;
            return Container(
              height: 42,
              decoration: BoxDecoration(
                color: total ? colors.totalTint : Colors.transparent,
                border: Border(bottom: BorderSide(color: colors.divider)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 26,
                    child: Center(
                      child: Text(
                        row.$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: colors.textSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (total)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(right: 7),
                      decoration: BoxDecoration(color: colors.totalDot, shape: BoxShape.circle),
                    ),
                  Expanded(
                    child: Text(
                      row.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 14,
                        color: colors.text,
                      ),
                    ),
                  ),
                  Text(
                    row.$3,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                      color: total ? colors.text : colors.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _LinksDemo extends StatelessWidget {
  final AppStrings t;
  const _LinksDemo({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final rows = [
      ('Z', '#F6E3D3', t.t('onboarding.demos.linkTitle'), t.t('onboarding.demos.linkDomain')),
      ('A', '#DCE4F3', t.t('onboarding.demos.link2Title'), t.t('onboarding.demos.link2Domain')),
    ];
    return _DemoFrame(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.content_paste, size: 15, color: colors.accent),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    t.t('onboarding.demos.copied'),
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: colors.accentSoftText,
                    ),
                  ),
                ),
                Text(
                  t.t('onboarding.demos.hintLinks'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 10, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ...rows.map((row) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colorFromHex(row.$2),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        row.$1,
                        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 17, color: colors.thumbLetter),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 13, color: colors.text),
                          ),
                          Text(
                            row.$4,
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.copy_rounded, size: 17, color: colors.textSecondary),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}

class _CommandsDemo extends StatelessWidget {
  final AppStrings t;
  const _CommandsDemo({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final rows = [
      (r'+', t.t('onboarding.demos.income'), t.t('onboarding.demos.exIncome'), colors.income),
      ('//', t.t('onboarding.demos.comment'), t.t('onboarding.demos.exComment'), colors.textSecondary),
      ('?', t.t('onboarding.demos.whatIf'), t.t('onboarding.demos.exWhatIf'), colors.accent),
      ('#', t.t('onboarding.demos.section'), t.t('onboarding.demos.exSection'), colors.totalDot),
      ('Σ', t.t('onboarding.demos.sum'), t.t('onboarding.demos.exSum'), colors.text),
      ('Σ', t.t('onboarding.demos.summary'), t.t('onboarding.demos.exSummary'), colors.accent),
      ('Aa', t.t('onboarding.demos.variable'), t.t('onboarding.demos.exVariable'), colors.income),
    ];
    return _DemoFrame(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: rows.map((row) {
          return Container(
            height: 24,
            margin: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    row.$1,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 9,
                      color: colors.chipText,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                SizedBox(
                  width: 76,
                  child: Text(
                    row.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: colors.text,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    row.$3,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 9, color: row.$4),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _GesturesDemo extends StatelessWidget {
  final AppStrings t;
  const _GesturesDemo({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return _DemoFrame(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: colorFromHex('#DDEBE5'), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    'R',
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.thumbLetter),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.t('onboarding.demos.linkTitle'),
                        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14, color: colors.text),
                      ),
                      Text(
                        t.t('onboarding.demos.linkDomain'),
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.arrow_back, size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(
                        t.t('onboarding.demos.edit'),
                        style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: colors.danger, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        t.t('onboarding.demos.delete'),
                        style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward, size: 16, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.t('onboarding.demos.hintGestures'),
            style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _LineActionsDemo extends StatelessWidget {
  final AppStrings t;
  const _LineActionsDemo({required this.t});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final actions = [
      (Icons.ios_share, t.t('menu.share')),
      (Icons.push_pin_outlined, t.t('menu.pin')),
      (Icons.bar_chart, t.t('menu.stats')),
      (Icons.copy, t.t('menu.copyLine')),
      (Icons.delete_outline, t.t('menu.delete')),
    ];
    return _DemoFrame(
      tall: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cena 25',
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w500, fontSize: 14, color: colors.text),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    r'$25.00',
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 13, color: colors.accent),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Container(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.divider),
              ),
              child: Column(
                children: actions.map((action) {
                  final danger = action.$1 == Icons.delete_outline;
                  return Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.menuDivider))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            action.$2,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: danger ? colors.danger : colors.text,
                            ),
                          ),
                        ),
                        Icon(action.$1, size: 14, color: danger ? colors.danger : colors.text),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
