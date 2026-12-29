import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../database/app_database.dart';
import '../database/daos/bill_dao.dart';
import 'settings_service.dart';

const String kBillNotificationCategoryId = 'recurring_bill_actions';
const String kActionPayBill = 'pay_bill';
const String kActionSnooze1Day = 'snooze_1d';

const String _kChannelId = 'rexxflow_bill_reminders';
const String _kChannelName = 'Recurring Bill Reminders';
const String _kChannelDescription =
    'Interactive reminders for upcoming and due recurring bills';

/// Background isolate handler for interactive notification action buttons
/// ("Pay Now" and "Snooze 1 Day") when the app is backgrounded or terminated.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  await NotificationService.handleBackgroundAction(response);
}

class BillNotificationPayload {
  const BillNotificationPayload({
    required this.billId,
    required this.title,
    required this.amountText,
    this.isTest = false,
  });

  final int billId;
  final String title;
  final String amountText;
  final bool isTest;

  String toJson() => jsonEncode({
        'billId': billId,
        'title': title,
        'amountText': amountText,
        'isTest': isTest,
      });

  static BillNotificationPayload? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final billId = map['billId'];
      if (billId is! int) return null;
      return BillNotificationPayload(
        billId: billId,
        title: (map['title'] as String?) ?? 'Recurring Bill',
        amountText: (map['amountText'] as String?) ?? '',
        isTest: (map['isTest'] as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }
}

class NotificationActionFeedback {
  const NotificationActionFeedback(this.message);

  final String message;
}

class NotificationService {
  NotificationService(this._db);

  final AppDatabase _db;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final StreamController<void> _openBillsController =
      StreamController<void>.broadcast();
  final StreamController<NotificationActionFeedback> _feedbackController =
      StreamController<NotificationActionFeedback>.broadcast();

  Stream<void> get onOpenBills => _openBillsController.stream;
  Stream<NotificationActionFeedback> get onFeedback =>
      _feedbackController.stream;

  bool _initialized = false;
  bool _pendingOpenBills = false;

  bool consumePendingOpenBills() {
    final val = _pendingOpenBills;
    _pendingOpenBills = false;
    return val;
  }

  static Future<void> _configureLocalTimeZone() async {
    tz.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Fall back to UTC if platform timezone lookup fails (e.g. unit tests).
    }
  }

  static NotificationDetails _buildBillNotificationDetails() {
    const androidActions = <AndroidNotificationAction>[
      AndroidNotificationAction(
        kActionPayBill,
        'Pay Now',
        showsUserInterface: false,
        cancelNotification: true,
      ),
      AndroidNotificationAction(
        kActionSnooze1Day,
        'Snooze 1 Day',
        showsUserInterface: false,
        cancelNotification: true,
      ),
    ];

    const androidDetails = AndroidNotificationDetails(
      _kChannelId,
      _kChannelName,
      channelDescription: _kChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
      actions: androidActions,
    );

    const darwinDetails = DarwinNotificationDetails(
      categoryIdentifier: kBillNotificationCategoryId,
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  static InitializationSettings _buildInitSettings() {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');

    final darwinCategories = <DarwinNotificationCategory>[
      DarwinNotificationCategory(
        kBillNotificationCategoryId,
        actions: <DarwinNotificationAction>[
          DarwinNotificationAction.plain(
            kActionPayBill,
            'Pay Now',
          ),
          DarwinNotificationAction.plain(
            kActionSnooze1Day,
            'Snooze 1 Day',
          ),
        ],
      ),
    ];

    final darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: darwinCategories,
    );

    return InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );
  }

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    await _configureLocalTimeZone();

    await _plugin.initialize(
      settings: _buildInitSettings(),
      onDidReceiveNotificationResponse: _handleForegroundResponse,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final resp = launchDetails?.notificationResponse;
      if (resp != null && (resp.actionId == null || resp.actionId!.isEmpty)) {
        _pendingOpenBills = true;
      }
    }

    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    if (kIsWeb) return false;

    if (Platform.isIOS || Platform.isMacOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    }

    return true;
  }

  Future<void> _handleForegroundResponse(NotificationResponse response) async {
    final payload = BillNotificationPayload.tryParse(response.payload);
    final actionId = response.actionId;

    if (actionId == kActionPayBill && payload != null) {
      if (payload.isTest) {
        _feedbackController.add(
          NotificationActionFeedback(
            'Test action: "${payload.title}" marked as paid',
          ),
        );
        return;
      }
      final bill = await _db.billDao.getBillById(payload.billId);
      if (bill != null) {
        await _db.billDao.markAsPaid(bill);
        _feedbackController.add(
          NotificationActionFeedback('Paid "${bill.title}"'),
        );
      }
      return;
    }

    if (actionId == kActionSnooze1Day && payload != null) {
      await _scheduleSnooze(payload);
      _feedbackController.add(
        NotificationActionFeedback(
          'Snoozed "${payload.title}" for 1 day',
        ),
      );
      return;
    }

    // Body tap -> open Recurring Bills tab.
    _openBillsController.add(null);
  }

  static Future<void> handleBackgroundAction(
    NotificationResponse response,
  ) async {
    final payload = BillNotificationPayload.tryParse(response.payload);
    if (payload == null) return;

    await _configureLocalTimeZone();
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(settings: _buildInitSettings());

    if (response.actionId == kActionPayBill && !payload.isTest) {
      final db = AppDatabase();
      try {
        final bill = await db.billDao.getBillById(payload.billId);
        if (bill != null) {
          await db.billDao.markAsPaid(bill);
        }
      } finally {
        await db.close();
      }
    } else if (response.actionId == kActionSnooze1Day) {
      final snoozeAt = tz.TZDateTime.now(tz.local).add(const Duration(days: 1));
      await plugin.zonedSchedule(
        id: _notificationIdForBill(payload.billId),
        scheduledDate: snoozeAt,
        notificationDetails: _buildBillNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Snoozed Bill: ${payload.title}',
        body: payload.amountText.isEmpty
            ? 'Reminder to pay ${payload.title}'
            : '${payload.amountText} • Tap Pay Now or open Rexxflow',
        payload: payload.toJson(),
      );
    }
  }

  Future<void> _scheduleSnooze(BillNotificationPayload payload) async {
    await initialize();
    final snoozeAt = tz.TZDateTime.now(tz.local).add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: _notificationIdForBill(payload.billId),
      scheduledDate: snoozeAt,
      notificationDetails: _buildBillNotificationDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Snoozed Bill: ${payload.title}',
      body: payload.amountText.isEmpty
          ? 'Reminder to pay ${payload.title}'
          : '${payload.amountText} • Tap Pay Now or open Rexxflow',
      payload: payload.toJson(),
    );
  }

  /// Computes the scheduled reminder [DateTime] for a bill, or null if the
  /// reminder time has already passed.
  static DateTime? computeReminderDateTime({
    required DateTime nextDueDate,
    required int daysBefore,
    required int hour,
    required int minute,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final targetDay = DateTime(
      nextDueDate.year,
      nextDueDate.month,
      nextDueDate.day,
    ).subtract(Duration(days: daysBefore));
    final scheduled = DateTime(
      targetDay.year,
      targetDay.month,
      targetDay.day,
      hour,
      minute,
    );
    if (scheduled.isAfter(current)) return scheduled;

    // If the configured "daysBefore" reminder already passed, but the bill is
    // still due today or overdue, schedule for today's reminder time if it
    // hasn't passed yet.
    final todayScheduled = DateTime(
      current.year,
      current.month,
      current.day,
      hour,
      minute,
    );
    if (todayScheduled.isAfter(current)) return todayScheduled;
    return null;
  }

  Future<void> syncBillReminders({
    required List<RecurringBillDetail> bills,
    required AppSettings settings,
  }) async {
    await initialize();
    if (kIsWeb) return;

    await _plugin.cancelAll();
    if (!settings.billRemindersEnabled || !settings.fullModeEnabled) return;

    final currency = settings.currency;
    final details = _buildBillNotificationDetails();

    for (final detail in bills) {
      final bill = detail.bill;
      if (!bill.isActive) continue;

      final scheduledLocal = computeReminderDateTime(
        nextDueDate: bill.nextDueDate,
        daysBefore: settings.billReminderDaysBefore,
        hour: settings.billReminderHour,
        minute: settings.billReminderMinute,
      );
      if (scheduledLocal == null) continue;

      final amountText = CurrencyFormatter.format(bill.amountMinor, currency);
      final dueLabel = DateFormat('MMM d').format(bill.nextDueDate);
      final payload = BillNotificationPayload(
        billId: bill.id,
        title: bill.title,
        amountText: amountText,
      );

      await _plugin.zonedSchedule(
        id: _notificationIdForBill(bill.id),
        scheduledDate: tz.TZDateTime.from(scheduledLocal, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Bill Due: ${bill.title}',
        body: '$amountText • Due $dueLabel (${detail.wallet.name})',
        payload: payload.toJson(),
      );
    }
  }

  Future<void> sendTestNotification({
    RecurringBillDetail? sampleBill,
    required CurrencyPreset currency,
  }) async {
    await initialize();
    final isSample = sampleBill == null;
    final billId = sampleBill?.bill.id ?? 999999;
    final title = sampleBill?.bill.title ?? 'Sample Internet Bill';
    final amountText = sampleBill != null
        ? CurrencyFormatter.format(sampleBill.bill.amountMinor, currency)
        : CurrencyFormatter.format(currency.decimalDigits == 0 ? 350000 : 4999, currency);

    final payload = BillNotificationPayload(
      billId: billId,
      title: title,
      amountText: amountText,
      isTest: isSample,
    );

    await _plugin.show(
      id: 999999,
      title: 'Bill Reminder: $title',
      body: '$amountText • Expand for Pay Now / Snooze actions',
      notificationDetails: _buildBillNotificationDetails(),
      payload: payload.toJson(),
    );
  }

  static int _notificationIdForBill(int billId) => 10000 + billId;

  void dispose() {
    _openBillsController.close();
    _feedbackController.close();
  }
}
