import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/bill.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'Bill reminders',
      channelDescription: 'Reminders before your bills are due',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Dar_es_Salaam'));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );

    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Schedules two reminders for a bill: 1 day before (9:00) and on the due day (9:00).
  /// Any old reminders for this bill are cancelled first.
  Future<void> scheduleForBill(Bill bill, int billId) async {
    await cancelForBill(billId);
    if (!bill.reminderEnabled || bill.isPaid) return;

    final due = DateTime(bill.dueDate.year, bill.dueDate.month, bill.dueDate.day, 9);
    final amount = NumberFormat('#,##0').format(bill.amount);

    await _scheduleAt(
      id: billId * 10 + 1,
      when: due.subtract(const Duration(days: 1)),
      title: 'Bill due tomorrow',
      body: '${bill.title} - TZS $amount',
    );
    await _scheduleAt(
      id: billId * 10 + 2,
      when: due,
      title: 'Bill due TODAY',
      body: '${bill.title} - TZS $amount',
    );
  }

  Future<void> cancelForBill(int billId) async {
    await _plugin.cancel(id: billId * 10 + 1);
    await _plugin.cancel(id: billId * 10 + 2);
  }

  /// For testing: fires a notification 10 seconds from now.
  Future<void> scheduleTestIn10Seconds() async {
    await _scheduleAt(
      id: 999999,
      when: DateTime.now().add(const Duration(seconds: 10)),
      title: 'Test reminder',
      body: 'Notifications are working!',
    );
  }

  Future<void> _scheduleAt({
    required int id,
    required DateTime when,
    required String title,
    required String body,
  }) async {
    final scheduled = tz.TZDateTime.from(when, tz.local);
    if (scheduled.isBefore(tz.TZDateTime.now(tz.local))) return; // already in the past

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}