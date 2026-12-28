import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Lets widget tests render the Windows/Mac layout on any machine.
@visibleForTesting
bool? debugIsDesktop;

/// True in the Windows and Mac apps, which share all the code with the phone
/// app but have a mouse, a physical keyboard and resizable windows.
bool get isDesktop => debugIsDesktop ?? (Platform.isWindows || Platform.isMacOS);
