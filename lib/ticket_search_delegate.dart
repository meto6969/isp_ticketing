import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'ticket_detail_screen.dart';

class TicketSearchDelegate extends SearchDelegate {
  @override
  String get searchFieldLabel => 'ابحث بالاسم، الرقم، أو ID...';

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () => query = '',
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildSearchResults();
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.isEmpty) {
      return const Center(child: Text("اكتب للبحث..."));
    }
    return _buildSearchResults();
  }

  Widget _buildSearchResults() {
    // تحديد نوع البحث (هل هو رقم هاتف؟ أم اسم؟)
    Query collection = FirebaseFirestore.instance.collection('tickets');
    Query? queryRef;

    if (RegExp(r'^[0-9]+$').hasMatch(query)) {
      // إذا كان المدخل أرقاماً فقط، ابحث في رقم الهاتف
      queryRef = collection.where('phone', isEqualTo: query);
      // ملاحظة: البحث برقم الهاتف يتطلب تطابقاً تاماً أو استخدام تقنية متقدمة
      // هنا سنبحث عن التطابق التام أو بداية الرقم إذا أمكن
      // للتبسيط في الفايربيس، سنقوم بجلب النتائج وتصفيتها
    } else {
      // بحث بالاسم (يبدأ بـ)
      queryRef = collection
          .where('customerName', isGreaterThanOrEqualTo: query)
          .where('customerName', isLessThan: '$query\uf8ff');
    }

    // الطريقة الأضمن للبحث الشامل (اسم، هاتف، ID) هي جلب آخر 100 تذكرة وتصفيتها محلياً
    // لأن الفايربيس محدود في البحث النصي الجزئي
    return StreamBuilder<QuerySnapshot>(
      stream: collection.orderBy('dateCreated', descending: true).limit(200).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        var docs = snapshot.data!.docs;

        // تصفية النتائج يدوياً (Client-side filtering) لضمان أفضل نتيجة
        var results = docs.where((doc) {
          var data = doc.data() as Map<String, dynamic>;
          String name = (data['customerName'] ?? '').toString().toLowerCase();
          String phone = (data['phone'] ?? '').toString();
          String id = doc.id;
          String q = query.toLowerCase();

          return name.contains(q) || phone.contains(q) || id.contains(q);
        }).toList();

        if (results.isEmpty) {
          return const Center(child: Text("لا توجد نتائج مطابقة"));
        }

        return ListView.builder(
          itemCount: results.length,
          itemBuilder: (context, index) {
            var data = results[index].data() as Map<String, dynamic>;
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.search)),
              title: Text(data['customerName'] ?? 'بدون اسم'),
              subtitle: Text("${data['phone'] ?? ''} - ${data['address'] ?? ''}"),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                close(context, null); // إغلاق البحث
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TicketDetailScreen(ticket: results[index])),
                );
              },
            );
          },
        );
      },
    );
  }
}