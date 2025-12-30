import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart'; // ✅ إضافة مكتبة المراسلة
import '../user_manager.dart';

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  // ---------------------------------------------------------------------------
  // ✅ 1. إعداد إشعارات الهاتف (FCM) + حل مشكلة الويب
  // ---------------------------------------------------------------------------
  Future<void> initNotifications() async {
    // 1. طلب الإذن
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('🔔 تم منح إذن الإشعارات');

      // 2. جلب التوكن (مع مفتاح VAPID للويب)
      try {
        String? token = await _messaging.getToken(
          // ⚠️ هام جداً: انسخ المفتاح من إعدادات مشروعك في Firebase Console
          // Project Settings -> Cloud Messaging -> Web configuration -> Generate key pair
          vapidKey: "BDMIu2zuitiUQHCMq4Q8j54dpzNROb-Rlt-omx3doEsP1JL-zYB8_TNNHLxkDTn8BJqy8aLInhKtRl5wFpYvfys",
        );

        print("🔥 FCM Token: $token");

        // (اختياري) هنا يمكنك حفظ التوكن في بيانات المستخدم إذا أردت إرسال إشعارات له لاحقاً
        // if (token != null) _saveTokenToDatabase(token);

      } catch (e) {
        print("❌ خطأ في جلب التوكن: $e");
      }
    } else {
      print('🔕 لم يتم منح إذن الإشعارات');
    }
  }

  // ---------------------------------------------------------------------------
  // ✅ 2. إدارة إشعارات قاعدة البيانات (التي تظهر داخل التطبيق)
  // ---------------------------------------------------------------------------

  // إرسال إشعار إلى قاعدة البيانات
  Future<void> sendNotification({
    required String title,
    required String body,
    required String toUser,
    required String type,
    String? relatedId,
  }) async {
    await _firestore.collection('notifications').add({
      'toUser': toUser,
      'title': title,
      'body': body,
      'type': type,
      'relatedId': relatedId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // جلب إشعاراتي
  Stream<QuerySnapshot> getMyNotifications() {
    // نتأكد أن الاسم ليس فارغاً لتجنب الأخطاء
    String myName = UserManager.myNameArabic.isNotEmpty ? UserManager.myNameArabic : "User";
    String target = UserManager.isAdmin ? "Admin" : myName;

    return _firestore
        .collection('notifications')
        .where('toUser', isEqualTo: target)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
  }

  // عد الإشعارات غير المقروءة
  Stream<QuerySnapshot> getUnreadCount() {
    String myName = UserManager.myNameArabic.isNotEmpty ? UserManager.myNameArabic : "User";
    String target = UserManager.isAdmin ? "Admin" : myName;

    return _firestore
        .collection('notifications')
        .where('toUser', isEqualTo: target)
        .where('isRead', isEqualTo: false)
        .snapshots();
  }

  // تحديد إشعار واحد كمقروء
  Future<void> markAsRead(String docId) async {
    await _firestore.collection('notifications').doc(docId).update({'isRead': true});
  }

  // تحديد الكل كمقروء
  Future<void> markAllAsRead() async {
    String myName = UserManager.myNameArabic.isNotEmpty ? UserManager.myNameArabic : "User";
    String target = UserManager.isAdmin ? "Admin" : myName;

    var snapshot = await _firestore
        .collection('notifications')
        .where('toUser', isEqualTo: target)
        .where('isRead', isEqualTo: false)
        .get();

    for (var doc in snapshot.docs) {
      doc.reference.update({'isRead': true});
    }
  }
}