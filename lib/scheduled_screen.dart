import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/firebase_helper.dart';

class ScheduledScreen extends StatefulWidget {
  const ScheduledScreen({super.key});

  @override
  State<ScheduledScreen> createState() => _ScheduledScreenState();
}

class _ScheduledScreenState extends State<ScheduledScreen> {
  final List<String> technicians = [
    'مرتضى محمد', 'محمود عامر', 'مصطفى سعيد', 'خضر سعدي', 'يوسف كريم',
    'عبدالله قاسم', 'مؤمن محمد', 'حسن عبد', 'مؤمل عباس', 'احمد فلاح',
  ];

  // دالة تفعيل التذكرة (نقلها من المجدولة إلى الحالية)
  void _activateTicket(String docId, Map<String, dynamic> oldData) {
    String? selectedTech;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("تفعيل التذكرة الآن"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("اختر الفني لتعيين المهمة له:"),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              items: technicians.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => selectedTech = v,
              decoration: const InputDecoration(labelText: "الفني المسؤول", border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () async {
              if (selectedTech == null) return;

              // 1. تجهيز البيانات الجديدة
              Map<String, dynamic> newData = {
                'customerName': oldData['customerName'],
                'phone': oldData['phone'],
                'address': oldData['address'],
                'operationType': oldData['operationType'],
                'description': oldData['description'],
                'status': 'Open',
                'technician': selectedTech, // تعيين الفني
                'dateCreated': Timestamp.now(), // وقت التفعيل هو وقت الإنشاء الجديد
              };

              // 2. إضافتها للتذاكر الحالية
              await FirebaseHelper().addTicket(newData);

              // 3. حذفها من المجدولة
              await FirebaseFirestore.instance.collection('scheduled_tickets').doc(docId).delete();

              if (!mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تفعيل التذكرة ونقلها للقائمة الرئيسية")));
            },
            child: const Text("تفعيل وإرسال"),
          )
        ],
      ),
    );
  }

  // دالة حذف التذكرة المجدولة
  void _deleteScheduled(String docId) {
    FirebaseFirestore.instance.collection('scheduled_tickets').doc(docId).delete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("التذاكر المجدولة (المستقبلية)"), backgroundColor: Colors.purple),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('scheduled_tickets').orderBy('scheduledDate').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          var docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text("لا توجد مواعيد مجدولة"));

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              Timestamp? scheduledTs = data['scheduledDate'];
              String dateStr = scheduledTs != null
                  ? "${scheduledTs.toDate().day}/${scheduledTs.toDate().month} - ${scheduledTs.toDate().hour}:${scheduledTs.toDate().minute}"
                  : "غير محدد";

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Colors.purple, child: Icon(Icons.alarm, color: Colors.white)),
                  title: Text(data['customerName'] ?? "", style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("الموعد: $dateStr\n${data['operationType'] ?? ''} - ${data['address'] ?? ''}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.play_circle_fill, color: Colors.green, size: 30),
                        tooltip: "تفعيل الآن",
                        onPressed: () => _activateTicket(docs[index].id, data),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deleteScheduled(docs[index].id),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}