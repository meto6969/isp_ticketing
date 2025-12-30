import 'dart:convert';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:timezone/data/latest.dart' as tz; // مهم للجدولة
import 'package:timezone/timezone.dart' as tz;

class NotificationHelper {
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  // 1. التهيئة (Init)
  static Future<void> init() async {
    if (!kIsWeb && Platform.isWindows) return; // تجاهل الويندوز مؤقتاً

    // تهيئة التوقيت للجدولة
    tz.initializeTimeZones();

    FirebaseMessaging messaging = FirebaseMessaging.instance;

    // طلب الإذن
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('🔔 إذن الإشعارات مقبول');

      // إعدادات التنبيه المحلي (أندرويد)
      if (!kIsWeb) {
        const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
        const InitializationSettings initSettings = InitializationSettings(android: androidSettings);
        await _localNotifications.initialize(initSettings);
      }

      // حفظ التوكن (أو تسجيل الجهاز)
      await registerDevice();
    }
  }

  // 2. دالة تسجيل الجهاز (كانت مفقودة وتسبب الخطأ الأول) ✅
  // هذه الدالة هي نفسها saveUserToken لكن غيرنا الاسم ليتطابق مع كودك القديم
  static Future<void> registerDevice() async {
    if (!kIsWeb && Platform.isWindows) return;

    String? token;
    try {
      if (kIsWeb) {
        // ⚠️ ضع مفتاح VAPID الخاص بك هنا
        String vapidKey = "BDMIu2zuitiUQHCMq4Q8j54dpzNROb-Rlt-omx3doEsP1JL-zYB8_TNNHLxkDTn8BJqy8aLInhKtRl5wFpYvfys	";
        token = await FirebaseMessaging.instance.getToken(vapidKey: vapidKey);
      } else {
        token = await FirebaseMessaging.instance.getToken();
      }

      String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (token != null && uid != null) {
        print("✅ تم تسجيل الجهاز: $token");
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'fcmToken': token,
          'platform': kIsWeb ? 'web' : 'mobile',
        });
      }
    } catch (e) {
      print("❌ خطأ في تسجيل الجهاز: $e");
    }
  }

  // 3. دالة جدولة التنبيهات (كانت مفقودة وتسبب الخطأ الثاني) ⏰
  static Future<void> scheduleNotification(int id, String title, String body, DateTime scheduledTime) async {
    if (kIsWeb) return; // الويب لا يدعم الجدولة المحلية بسهولة

    try {
      await _localNotifications.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(scheduledTime, tz.local), // تحويل الوقت
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'scheduled_channel',
            'Scheduled Tickets',
            channelDescription: 'Tunkier reminders',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
      print("⏰ تم جدولة التنبيه بنجاح في: $scheduledTime");
    } catch (e) {
      print("❌ خطأ في الجدولة: $e");
    }
  }

  // 4. دالة إرسال التنبيه للفني (موجودة سابقاً) 📤
  static Future<void> sendPushNotification(String techName, String clientName) async {
    // ... (نفس الكود السابق للإرسال) ...
    try {
      var snapshot = await FirebaseFirestore.instance.collection('users').where('name', isEqualTo: techName).get();
      if (snapshot.docs.isEmpty) return;

      String? techToken = snapshot.docs.first.data()['fcmToken'];
      if (techToken == null) return;

      // ⚠️ ضع Server Key هنا
      String serverKey = "AAAArH_...............ضع_مفتاح_السيرفر_هنا...............";

      await http.post(
        Uri.parse('https://fcm.googleapis.com/fcm/send'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'key=$serverKey'},
        body: jsonEncode({
          'to': techToken,
          'priority': 'high',
          'notification': {
            'title': '🚀 تذكرة جديدة!',
            'body': 'العميل: $clientName',
            'sound': 'default'
          },
          'data': {'type': 'ticket', 'click_action': 'FLUTTER_NOTIFICATION_CLICK'}
        }),
      );
    } catch (e) {
      print("❌ خطأ في الإرسال: $e");
    }
  }
}