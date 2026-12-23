import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/store.dart';
import '../theme/app_theme.dart';

/// One short tip shown in place, right where it is useful. Dismissing it
/// removes it for good.
class TipCard extends StatelessWidget {
  final String id;
  const TipCard({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final foreground = onAccent(colors);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -6,
            left: 28,
            child: Transform.rotate(
              angle: 0.785398,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 8, 4),
            decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t.t('tips.$id.title'),
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 16, color: foreground),
                ),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    t.t('tips.$id.body'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 14.5, height: 1.42, color: foreground),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => store.dismissTip(id),
                    child: Text(
                      t.t('tips.ok'),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: foreground,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
