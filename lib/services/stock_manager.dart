import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class StockManager {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // جلب رصيد الشركة (الإحصائيات العامة)
  Stream<DocumentSnapshot> getMainWarehouseStream() {
    return _firestore.collection('company_stats').doc('warehouse').snapshots();
  }

  // ✅ جلب رصيد الفني الحالي (ضروري لصفحة الفني)
  Stream<DocumentSnapshot> getMyStockStream() {
    User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();
    return _firestore.collection('users').doc(user.uid).snapshots();
  }

  // ✅ دالة الإضافة للمخزن (مع منع التكرار وتحديث العدادات)
  Future<void> addItemToWarehouse(String category, String name, int quantity, int valuePerUnit) async {
    CollectionReference itemsRef = _firestore.collection('company_stats').doc('warehouse').collection('items');

    // 1. البحث عن عنصر بنفس الاسم والقسم
    var querySnapshot = await itemsRef
        .where('category', isEqualTo: category)
        .where('name', isEqualTo: name)
        .limit(1)
        .get();

    if (querySnapshot.docs.isNotEmpty) {
      // 🔄 موجود مسبقاً: تحديث الكمية فقط
      var doc = querySnapshot.docs.first;
      await doc.reference.update({
        'quantity': FieldValue.increment(quantity),
        'dateUpdated': FieldValue.serverTimestamp(),
      });
    } else {
      // ➕ غير موجود: إنشاء جديد
      await itemsRef.add({
        'category': category,
        'name': name,
        'quantity': quantity,
        'value': valuePerUnit,
        'dateAdded': FieldValue.serverTimestamp(),
      });
    }

    // 2. تحديث الإحصائيات العامة (الأرقام العلوية)
    int totalVal = (category == 'cables') ? (quantity * valuePerUnit) : quantity;
    Map<String, dynamic> statsUpdate = {};

    if (category == 'cables') {
      statsUpdate['cable_stock'] = FieldValue.increment(totalVal); // إجمالي الأمتار (للصرف)
      statsUpdate['cable_count'] = FieldValue.increment(quantity); // إجمالي عدد البكرات (للعرض)
    } else if (category == 'onus') {
      statsUpdate['onu_stock'] = FieldValue.increment(quantity);
      statsUpdate['onu_count'] = FieldValue.increment(quantity);
    } else if (category == 'routers') {
      statsUpdate['router_stock'] = FieldValue.increment(quantity);
      statsUpdate['router_count'] = FieldValue.increment(quantity);
    }

    await _firestore.collection('company_stats').doc('warehouse').set(statsUpdate, SetOptions(merge: true));
  }

  // جلب العناصر التفصيلية (للقوائم المنسدلة وشاشة الجرد)
  Stream<QuerySnapshot> getWarehouseItemsStream() {
    return _firestore.collection('company_stats').doc('warehouse').collection('items').orderBy('dateAdded', descending: true).snapshots();
  }

  // دالة الحذف من المخزن
  Future<void> deleteItem(String docId, String category, int quantity, int value) async {
    await _firestore.collection('company_stats').doc('warehouse').collection('items').doc(docId).delete();

    // تنقيص الإحصائيات عند الحذف
    int totalVal = (category == 'cables') ? (quantity * value) : quantity;
    Map<String, dynamic> statsUpdate = {};

    if (category == 'cables') {
      statsUpdate['cable_stock'] = FieldValue.increment(-totalVal);
      statsUpdate['cable_count'] = FieldValue.increment(-quantity);
    } else if (category == 'onus') {
      statsUpdate['onu_stock'] = FieldValue.increment(-quantity);
      statsUpdate['onu_count'] = FieldValue.increment(-quantity);
    } else if (category == 'routers') {
      statsUpdate['router_stock'] = FieldValue.increment(-quantity);
      statsUpdate['router_count'] = FieldValue.increment(-quantity);
    }

    await _firestore.collection('company_stats').doc('warehouse').update(statsUpdate);
  }

  // ✅ نقل مواد للفني (الصرف) - يخصم من الإجمالي العام
  Future<void> transferToTechnician(String techId, int c, int o, int r) async {
    DocumentReference warehouseRef = _firestore.collection('company_stats').doc('warehouse');
    DocumentReference techRef = _firestore.collection('users').doc(techId);

    return _firestore.runTransaction((transaction) async {
      DocumentSnapshot warehouseSnap = await transaction.get(warehouseRef);

      if (!warehouseSnap.exists) throw "المخزن الرئيسي فارغ!";

      Map<String, dynamic> wData = warehouseSnap.data() as Map<String, dynamic>;
      int wCable = wData['cable_stock'] ?? 0; // الفحص بالأمتار
      int wOnu = wData['onu_stock'] ?? 0;
      int wRouter = wData['router_stock'] ?? 0;

      if (wCable < c) throw "لا يوجد كيبل كافٍ (أمتار) في المخزن!";
      if (wOnu < o) throw "لا يوجد ONU كافٍ في المخزن!";
      if (wRouter < r) throw "لا يوجد راوترات كافية في المخزن!";

      transaction.update(warehouseRef, {
        'cable_stock': FieldValue.increment(-c),
        'onu_stock': FieldValue.increment(-o),
        'router_stock': FieldValue.increment(-r),
      });

      transaction.update(techRef, {
        'cable_stock': FieldValue.increment(c),
        'onu_stock': FieldValue.increment(o),
        'router_stock': FieldValue.increment(r),
      });
    });
  }

  // ✅ إضافة رصيد يدوي للفني (للحالات الطارئة أو التصحيح)
  Future<void> addStock(String userId, int cable, int onu, int router) async {
    await _firestore.collection('users').doc(userId).update({
      'cable_stock': FieldValue.increment(cable),
      'onu_stock': FieldValue.increment(onu),
      'router_stock': FieldValue.increment(router),
    });
  }

  // ✅ خصم من الفني (عند الاستهلاك في التذاكر)
  Future<bool> deductStock(String userId, int cable, int onu, int router) async {
    try {
      DocumentReference userRef = _firestore.collection('users').doc(userId);
      DocumentSnapshot snap = await userRef.get();

      if (!snap.exists) return false;
      Map<String, dynamic> data = snap.data() as Map<String, dynamic>;

      int currentCable = data['cable_stock'] ?? 0;
      int currentOnu = data['onu_stock'] ?? 0;
      int currentRouter = data['router_stock'] ?? 0;

      if (currentCable >= cable && currentOnu >= onu && currentRouter >= router) {
        await userRef.update({
          'cable_stock': FieldValue.increment(-cable),
          'onu_stock': FieldValue.increment(-onu),
          'router_stock': FieldValue.increment(-router),
        });
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // ✅ إرجاع المواد للمخزن الرئيسي (الدالة التي سألت عنها) 👇
  Future<void> returnToWarehouse(String techId, int c, int o, int r) async {
    DocumentReference warehouseRef = _firestore.collection('company_stats').doc('warehouse');

    // إعادة الكميات للمخزن الرئيسي
    await warehouseRef.update({
      'cable_stock': FieldValue.increment(c),
      'onu_stock': FieldValue.increment(o),
      'router_stock': FieldValue.increment(r),
    });

    // ملاحظة: تم الخصم من الفني مسبقاً باستخدام deductStock قبل استدعاء هذه الدالة
  }
}