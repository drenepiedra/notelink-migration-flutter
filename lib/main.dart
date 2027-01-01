import 'dart:async';
import 'dart:ui' show AppExitResponse, DartPluginRegistrant;

import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/platform.dart';
import 'core/store.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/home_widget.dart';
import 'services/notifications.dart';
import 'theme/app_theme.dart';
import 'widgets/desktop_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['TinyASR'], await rootBundle.loadString('native/tinyasr/LICENSE'));
    yield LicenseEntryWithLineBreaks(const ['PaddleOCR'], await rootBundle.loadString('native/ocr/LICENSE'));
    yield LicenseEntryWithLineBreaks(const ['ONNX Runtime'], await rootBundle.loadString('native/ocr/LICENSE-onnxruntime'));
  });
  await initializeDateFormatting('es');
  await initializeDateFormatting('en');
  final store = AppStore();
  await store.load();
  try {
    await NotificationService.initialize();
    unawaited(NotificationService.sync(store.calendarEntries, store.strings));
    _keepDailyReminder(store);
    if (await NotificationService.openedFromDaily()) store.requestQuickAdd('type');
  } catch (_) {
    // Notifications are optional; never block startup.
  }
  HomeWidgetService.attach(store);
  if (isDesktop) {
    // Closing the window right after typing must not lose the last change.
    AppLifecycleListener(
      onExitRequested: () async {
        await store.flush();
        return AppExitResponse.exit;
      },
    );
  }
  runApp(
    ChangeNotifierProvider.value(
      value: store,
      child: const NoteLinkApp(),
    ),
  );
}

/// Runs without a screen to redraw the home screen widget after an expense is
/// written on it while the app is closed.
@pragma('vm:entry-point')
Future<void> widgetMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await HomeWidgetService.refreshInBackground();
}

/// Schedules the daily reminder again whenever its time, its switch or the
/// language changes.
void _keepDailyReminder(AppStore store) {
  NotificationService.onDailyTap = () => store.requestQuickAdd('type');
  String? current;
  void sync() {
    final next = '${store.dailyReminder}|${store.dailyReminderTime}|${store.language}';
    if (next == current) return;
    current = next;
    unawaited(NotificationService.syncDaily(store.dailyReminder ? store.dailyReminderTime : null, store.strings));
  }

  sync();
  store.addListener(sync);
}

class NoteLinkApp extends StatelessWidget {
  const NoteLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    context.select<AppStore, String>(
      (store) => '${store.darkMode}|${store.appearance}|${store.colorTheme}|${store.language}|${store.fontScale}',
    );
    final store = context.read<AppStore>();
    final base = store.darkMode ? darkColors : lightColors;
    final palette = getPalette(store.colorTheme);
    final colors = palette?.colors ?? base;
    final dark = palette?.dark ?? store.darkMode;
    final overlayStyle = dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
    return AppTheme(
      colors: colors,
      dark: dark,
      modern: store.appearance == 'pro',
      fontScale: store.fontScale,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: colors.bg,
          systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        ),
        child: MaterialApp(
          title: 'NoteLink',
          debugShowCheckedModeBanner: false,
          theme: buildMaterialTheme(colors, dark),
          themeAnimationDuration: const Duration(milliseconds: 240),
          themeAnimationCurve: Curves.easeOutCubic,
          locale: Locale(store.language),
          supportedLocales: const [Locale('es'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(store.fontScale),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const _AppGate(),
        ),
      ),
    );
  }
}

class _AppGate extends StatelessWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: store.hasSeenOnboarding
          ? const HomeScreen(key: ValueKey('home'))
          : isDesktop
              ? const DesktopPage(key: ValueKey('onboarding'), maxWidth: 520, child: OnboardingScreen())
              : const OnboardingScreen(key: ValueKey('onboarding')),
    );
  }
}
