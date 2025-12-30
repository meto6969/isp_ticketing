import 'package:shared_preferences/shared_preferences.dart';

class UserManager {
  // معرف المستخدم
  static String myId = "";

  static bool isAdmin = false;
  static String myNameArabic = "";
  static String myEmail = "";

  // متغير لتاريخ التصفير
  static DateTime? lastResetDate;

  // تحميل البيانات عند فتح التطبيق
  static Future<void> loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    myId = prefs.getString('user_id') ?? "";
    String role = prefs.getString('user_role') ?? 'tech';
    isAdmin = (role == 'admin');

    myNameArabic = prefs.getString('user_name_ar') ?? "";
    myEmail = prefs.getString('user_email') ?? "";

    String? dateStr = prefs.getString('reset_date');
    if (dateStr != null) {
      lastResetDate = DateTime.parse(dateStr);
    }
  }

  // حفظ البيانات عند تسجيل الدخول
  static Future<void> saveUserData(String uid, String email, String role, String name) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setString('user_id', uid);
    await prefs.setString('user_role', role);
    await prefs.setString('user_name_ar', name);
    await prefs.setString('user_email', email);

    // تحديث المتغيرات في الذاكرة فوراً
    myId = uid;
    isAdmin = (role == 'admin');
    myNameArabic = name;
    myEmail = email;
  }

  // دالة تصفير العدادات
  static Future<void> resetStats() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    DateTime now = DateTime.now();

    await prefs.setString('reset_date', now.toIso8601String());
    lastResetDate = now;
  }

  // ✅✅ دالة تسجيل الخروج (هذه هي الدالة الناقصة) ✅✅
  static Future<void> logout() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear(); // حذف كل البيانات المحفوظة في الجهاز

    // تصفير المتغيرات في الذاكرة
    myId = "";
    isAdmin = false;
    myNameArabic = "";
    myEmail = "";
  }
}