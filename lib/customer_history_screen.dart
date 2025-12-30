import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'ticket_detail_screen.dart'; // لفتح التفاصيل القديمة

class CustomerHistoryScreen extends StatelessWidget {
  final String customerName;
  final String customerPhone;

  const CustomerHistoryScreen({super.key, required this.customerName, required this.customerPhone});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("سجل: $customerName"),
        backgroundColor: Colors.indigo,
      ),
      body: StreamBuilder<QuerySnapshot>(
        // البحث عن التذاكر بنفس الاسم أو رقم الهاتف
        stream: FirebaseFirestore.instance
            .collection('tickets')
            .where('customerName', isEqualTo: customerName)
            .orderBy('dateCreated', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          var docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text("لا يوجد سجل سابق لهذا المشترك"));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              String status = data['status'] ?? '';

              // تحديد اللون
              Color statusColor = Colors.grey;
              if (status == 'Done') statusColor = Colors.green;
              if (status == 'Open') statusColor = Colors.red;
              if (status == 'In Progress') statusColor = Colors.blue;

              return Card(
                elevation: 2,
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: statusColor.withOpacity(0.1),
                    child: Icon(
                      status == 'Done' ? Icons.check : Icons.history,
                      color: statusColor,
                    ),
                  ),
                  title: Text(data['issueType'] ?? data['operationType'] ?? "غير محدد"),
                  subtitle: Text(_formatDate(data['dateCreated'])),
                  trailing: Text(
                    status == 'Done' ? "منجزة" : status,
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                  ),
                  onTap: () {
                    // ✅✅ التصحيح هنا: تمرير التذكرة كاملة ✅✅
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => TicketDetailScreen(ticket: docs[index]))
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return "";
    if (timestamp is Timestamp) {
      DateTime d = timestamp.toDate();
      return "${d.day}/${d.month}/${d.year}";
    }
    return "";
  }
}