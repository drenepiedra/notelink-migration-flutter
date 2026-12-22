import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/platform.dart';
import '../theme/app_theme.dart';

/// Route for the app's full screens. On the computer the content keeps a
/// readable width in the middle of the window and Esc goes back.
Route<T> appRoute<T>(Widget page) => MaterialPageRoute<T>(
      builder: (_) => isDesktop ? DesktopPage(child: page) : page,
    );

/// Centers a phone-like screen in the computer's window.
class DesktopPage extends StatelessWidget {
  final double maxWidth;
  final Widget child;
  const DesktopPage({super.key, this.maxWidth = 760, required this.child});

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: AppTheme.of(context).colors.bg,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
