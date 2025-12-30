import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/notification_service.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("الإشعارات 🔔"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all, color: Colors.blue),
            onPressed: () => NotificationService().markAllAsRead(),
            tooltip: "تحديد الكل كمقروء",
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: NotificationService().getMyNotifications(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            // ⚠️ ملاحظة هامة: إذا ظهر خطأ هنا في التيرمنال يطلب إنشاء Index، انسخ الرابط وافتحه
            return Center(child: Text("خطأ: ${snapshot.error}"));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          var docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.notifications_off_outlined, size: 70, color: Colors.grey[300]), const Text("لا توجد إشعارات", style: TextStyle(color: Colors.grey))]));
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (ctx, i) => const Divider(height: 1),
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              bool isRead = data['isRead'] ?? false;
              IconData icon = data['type'] == 'ticket' ? Icons.confirmation_number : Icons.notifications;
              Color color = data['type'] == 'ticket' ? Colors.orange : Colors.blue;

              return Container(
                color: isRead ? Colors.white : Colors.blue.withOpacity(0.05),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: color.withOpacity(0.1), child: Icon(icon, color: color)),
                  title: Text(data['title'] ?? "", style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold)),
                  subtitle: Text(data['body'] ?? ""),
                  trailing: !isRead ? const CircleAvatar(radius: 5, backgroundColor: Colors.red) : null,
                  onTap: () => NotificationService().markAsRead(docs[index].id),
                ),
              );
            },
          );
        },
      ),
    );
  }
}