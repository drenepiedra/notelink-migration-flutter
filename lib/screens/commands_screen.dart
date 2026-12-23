import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/platform.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';

class CommandsScreen extends StatelessWidget {
  const CommandsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final rows = [
      if (isDesktop)
        (
          code: Platform.isMacOS ? '⌘' : 'Ctrl',
          title: t.t('commands.shortcutsTitle'),
          text: t.t('commands.shortcutsText', {'m': Platform.isMacOS ? '⌘' : 'Ctrl'}),
          example: t.t('commands.shortcutsExample'),
        ),
      (code: 'Aa', title: t.t('commands.freeTitle'), text: t.t('commands.freeText'), example: t.t('commands.freeExample')),
      (code: '#', title: t.t('commands.tagTitle'), text: t.t('commands.tagText'), example: t.t('commands.tagExample')),
      (code: '↵', title: t.t('commands.splitTitle'), text: t.t('commands.splitText'), example: t.t('commands.splitExample')),
      (code: '+ − × ÷', title: t.t('commands.operationsTitle'), text: t.t('commands.operationsText'), example: t.t('commands.operationsExample')),
      (code: '%', title: t.t('commands.percentTitle'), text: t.t('commands.percentText'), example: t.t('commands.percentExample')),
      (code: '×', title: t.t('commands.quantityTitle'), text: t.t('commands.quantityText'), example: t.t('commands.quantityExample')),
      (code: '10–20', title: t.t('commands.rangeTitle'), text: t.t('commands.rangeText'), example: t.t('commands.rangeExample')),
      (code: '+', title: t.t('commands.incomeTitle'), text: t.t('commands.incomeText'), example: t.t('commands.incomeExample')),
      (code: '◎', title: t.t('commands.goalTitle'), text: t.t('commands.goalText'), example: t.t('commands.goalExample')),
      (code: '//', title: t.t('commands.commentTitle'), text: t.t('commands.commentText'), example: t.t('commands.commentExample')),
      (code: '?', title: t.t('commands.whatIfTitle'), text: t.t('commands.whatIfText'), example: t.t('commands.whatIfExample')),
      (code: '#', title: t.t('commands.sectionTitle'), text: t.t('commands.sectionText'), example: t.t('commands.sectionExample')),
      (code: 'Σ', title: t.t('commands.totalTitle'), text: t.t('commands.totalText'), example: t.t('commands.totalExample')),
      (code: 'Σ', title: t.t('commands.summaryTitle'), text: t.t('commands.summaryText'), example: t.t('commands.summaryExample')),
      (code: 'Var', title: t.t('commands.variableTitle'), text: t.t('commands.variableText'), example: t.t('commands.variableExample')),
      (code: '3k', title: t.t('commands.magnitudeTitle'), text: t.t('commands.magnitudeText'), example: t.t('commands.magnitudeExample')),
    ];

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.t('commands.title'),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 20, color: colors.text),
            ),
            Text(
              t.t('commands.subtitle'),
              style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
            ),
          ],
        ),
        backgroundColor: colors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: colors.card, shape: BoxShape.circle),
                  child: Icon(Icons.info_outline, size: 18, color: colors.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.t('commands.introTitle'),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: colors.accentSoftText,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.t('commands.intro'),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          height: 1.38,
                          color: colors.accentSoftText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final row in rows) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.divider),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    constraints: const BoxConstraints(minWidth: 52),
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      row.code,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: colors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.title,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          row.text,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 13,
                            height: 1.38,
                            color: colors.textSecondary,
                          ),
                        ),
                        if (row.example.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('→', style: TextStyle(color: colors.accent, fontWeight: FontWeight.w700, fontSize: 13)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  row.example,
                                  style: TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontSize: 12,
                                    color: colors.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            t.t('commands.footer'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              height: 1.4,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
