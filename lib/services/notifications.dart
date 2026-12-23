import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/evaluator.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/time_utils.dart';

/// On-device reminders for calendar entries: one 2 days before and one on the
/// day itself, at the time the user picked.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const String _channelId = 'calendar-reminders';
  static const String _payloadPrefix = 'calendar:';
  static const String _dailyPayload = 'daily';
  static const int _dailyId = 710001;

  /// Called when the daily reminder is tapped with the app open.
  static void Function()? onDailyTap;

  /// Windows cannot repeat a notification every day by itself.
  static bool get supportsDaily => !Platform.isWindows;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Fall back to the default location.
    }
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permission is asked when the user turns on the first reminder.
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        windows: WindowsInitializationSettings(
          appName: 'NoteLink',
          appUserModelId: 'DannStone.NoteLink',
          guid: '6f0c1a52-9d0e-4f53-8a57-2f6b1c3e7d94',
        ),
      );
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          if (response.payload == _dailyPayload) onDailyTap?.call();
        },
      );
    } catch (_) {
      // Notifications unavailable on this platform/build.
    }
  }

  static Future<bool> requestPermission() async {
    await initialize();
    try {
      if (Platform.isWindows) return true;
      if (Platform.isMacOS) {
        final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
        return await mac?.requestPermissions(alert: true, sound: true) ?? false;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasPermission() async {
    await initialize();
    try {
      if (Platform.isWindows) return true;
      if (Platform.isMacOS) {
        final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
        return (await mac?.checkPermissions())?.isEnabled ?? false;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// True when the app was opened by tapping the daily reminder.
  static Future<bool> openedFromDaily() async {
    await initialize();
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      return details?.didNotificationLaunchApp == true && details?.notificationResponse?.payload == _dailyPayload;
    } catch (_) {
      return false;
    }
  }

  /// Schedules the daily reminder at [time] ('HH:MM'), or removes it when null.
  static Future<void> syncDaily(String? time, AppStrings strings) async {
    if (!supportsDaily) return;
    await initialize();
    try {
      await _plugin.cancel(id: _dailyId);
      if (time == null || !await hasPermission()) return;
      final parts = time.split(':').map(int.parse).toList();
      final now = tz.TZDateTime.now(tz.local);
      var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, parts[0], parts[1]);
      if (!next.isAfter(now)) next = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, parts[0], parts[1]);
      await _plugin.zonedSchedule(
        id: _dailyId,
        title: strings.t('reminder.title'),
        body: strings.t('reminder.body'),
        scheduledDate: next,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'daily-reminder',
            strings.t('reminder.setting'),
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          macOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: await _scheduleMode(),
        matchDateTimeComponents: DateTimeComponents.time,
        payload: _dailyPayload,
      );
    } catch (_) {
      // Notifications unavailable: the app works the same without them.
    }
  }

  /// Before Android 12 an inexact alarm can be hours late, and exact ones need
  /// no permission. From Android 12 on, inexact ones are at most an hour late.
  static Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static int _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static Future<void> _cancelEntry(String entryId) async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final request in pending) {
        if (request.payload == '$_payloadPrefix$entryId') {
          await _plugin.cancel(id: request.id);
        }
      }
    } catch (_) {
      // Nothing scheduled.
    }
  }

  static Future<void> cancelEntry(String entryId) => _cancelEntry(entryId);

  static Future<void> scheduleEntry(CalendarEntry entry, AppStrings strings) async {
    if (!entry.notify) return;
    await initialize();
    if (!await hasPermission()) return;
    await _cancelEntry(entry.id);
    final now = DateTime.now();
    final occurrences = upcomingOccurrences(entry.toJson(), now, entry.recurrence == 'monthly' ? 3 : 1);
    for (final occurrence in occurrences) {
      final date = occurrence['date'] as String;
      final time = occurrence['time'] as String;
      final occurrenceDay = entryDateTime(date, time);
      if (occurrenceDay == null) continue;
      final reminders = reminderDates(date, time, now);
      for (var i = 0; i < reminders.length; i++) {
        final reminder = reminders[i];
        final sameDay = reminder.year == occurrenceDay.year &&
            reminder.month == occurrenceDay.month &&
            reminder.day == occurrenceDay.day;
        final type = strings.t(entry.kind == 'income' ? 'calendar.entryIncome' : 'calendar.entryExpense');
        final amount = formatCurrency(entry.amount, null, true);
        final label = entry.label.trim();
        final body = label.isNotEmpty
            ? strings.t('calendar.notifyBodyLabeled', {'label': label, 'type': type, 'amount': amount})
            : strings.t('calendar.notifyBody', {'type': type, 'amount': amount});
        try {
          await _plugin.zonedSchedule(
            id: (_stableHash(entry.id) + i * 7919 + occurrenceDay.day) & 0x7fffffff,
            title: strings.t(sameDay ? 'calendar.notifyTodayTitle' : 'calendar.notifySoonTitle'),
            body: body,
            scheduledDate: tz.TZDateTime.from(reminder, tz.local),
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                _channelId,
                strings.t('calendar.channelName'),
                channelDescription: strings.t('calendar.channelName'),
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
              ),
              macOS: const DarwinNotificationDetails(),
              windows: const WindowsNotificationDetails(),
            ),
            androidScheduleMode: await _scheduleMode(),
            payload: '$_payloadPrefix${entry.id}',
          );
        } catch (_) {
          // Schedule full/unavailable: keep the app usable.
        }
      }
    }
  }

  static Future<void> sync(List<CalendarEntry> entries, AppStrings strings) async {
    await initialize();
    if (!await hasPermission()) return;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final request in pending) {
        if (request.payload?.startsWith(_payloadPrefix) == true) {
          await _plugin.cancel(id: request.id);
        }
      }
    } catch (_) {
      return;
    }
    for (final entry in entries) {
      if (entry.notify) await scheduleEntry(entry, strings);
    }
  }
}
