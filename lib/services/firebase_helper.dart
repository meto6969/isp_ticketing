import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart'; // ✅ نحتاجه لتحديث الموقع
import '../user_manager.dart';

class FirebaseHelper {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ==============================
  // 1. المصادقة (Auth)
  // ==============================
  Future<User?> login(String email, String password) async {
    try {
      UserCredential cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
      return cred.user;
    } catch (e) {
      print("Login Error: $e");
      return null;
    }
  }

  // ==============================
  // 2. إدارة التذاكر (Tickets)
  // ==============================

  // إضافة تذكرة جديدة
  Future<void> addTicket(Map<String, dynamic> ticketData) async {
    await _firestore.collection('tickets').add(ticketData);
  }

  // إضافة تذكرة مجدولة (Scheduled)
  Future<void> addScheduledTicket(Map<String, dynamic> ticketData) async {
    await _firestore.collection('scheduled_tickets').add(ticketData);
  }

  // تحديث حالة التذكرة
  Future<void> updateTicketStatus(String ticketId, String status) async {
    await _firestore.collection('tickets').doc(ticketId).update({
      'status': status,
    });
  }

  // تحديث بيانات التذكرة (الإغلاق، التفاصيل، الصور)
  Future<void> updateTicketData(String ticketId, Map<String, dynamic> data) async {
    await _firestore.collection('tickets').doc(ticketId).update(data);
  }

  // معرفة عدد تذاكر الزبون (للتأكد هل هو جديد أم قديم)
  Future<int> getCustomerHistoryCount(String customerName) async {
    if (customerName.isEmpty) return 0;
    var query = await _firestore
        .collection('tickets')
        .where('customerName', isEqualTo: customerName)
        .get();
    return query.docs.length;
  }

  // ==============================
  // 3. إدارة المواد (Materials)
  // ==============================

  // طلب مواد (محدث مع extraData للأرقام) ✅
  // طلب مواد (تأكد أن الدالة تبدو هكذا تماماً)
  Future<void> requestMaterial(String cables, String devices, String notes, {Map<String, dynamic>? extraData}) async {
    String uid = _auth.currentUser?.uid ?? UserManager.myId;
    String name = UserManager.myNameArabic;

    Map<String, dynamic> data = {
      'techId': uid,
      'techName': name,
      'cables': cables,
      'devices': devices,
      'notes': notes,
      'status': 'Pending',
      'dateRequested': FieldValue.serverTimestamp(),
    };

    // إضافة الأرقام إذا وجدت
    if (extraData != null) {
      data.addAll(extraData);
    }

    await _firestore.collection('material_requests').add(data);
  }

  // جلب طلباتي (للفني)
  Stream<QuerySnapshot> getMyMaterialRequests() {
    String uid = _auth.currentUser?.uid ?? UserManager.myId;
    return _firestore
        .collection('material_requests')
        .where('techId', isEqualTo: uid)
        .orderBy('dateRequested', descending: true)
        .snapshots();
  }

  // جلب كل الطلبات (للمدير) ✅
  Stream<QuerySnapshot> getAllMaterialRequests() {
    return _firestore
        .collection('material_requests')
        .orderBy('dateRequested', descending: true)
        .snapshots();
  }

  // تحديث حالة الطلب (للمدير) ✅
  Future<void> updateMaterialStatus(String docId, String status) async {
    await _firestore.collection('material_requests').doc(docId).update({
      'status': status,
    });
  }

  // تحديث عام لطلب المواد (للموافقة مع الكميات) ✅
  Future<void> updateMaterialRequest(String docId, Map<String, dynamic> data) async {
    await _firestore.collection('material_requests').doc(docId).update(data);
  }

  // حذف الطلب
  Future<void> deleteMaterialRequest(String docId) async {
    await _firestore.collection('material_requests').doc(docId).delete();
  }

  // ==============================
  // 4. تتبع الفنيين والموقع (Tracking)
  // ==============================

  // تحديث موقعي الحالي (للفني) ✅
  Future<void> updateMyLocation() async {
    String uid = _auth.currentUser?.uid ?? UserManager.myId;
    if (uid.isEmpty) return;

    try {
      // التأكد من الأذونات أولاً
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);

      // تحديث الموقع في قاعدة البيانات
      await _firestore.collection('users').doc(uid).set({
        'latitude': position.latitude,
        'longitude': position.longitude,
        'last_location_update': FieldValue.serverTimestamp(),
        'isOnline': true,
      }, SetOptions(merge: true)); // merge لعدم مسح البيانات الأخرى كالاسم

    } catch (e) {
      print("Error updating location: $e");
    }
  }

  // جلب مواقع الفنيين (للمدير في الخريطة) ✅
  Stream<QuerySnapshot> getTechniciansLocations() {
    // نجلب المستخدمين الذين لديهم صلاحية tech (أو الكل)
    return _firestore.collection('users').where('role', isEqualTo: 'tech').snapshots();
  }
}