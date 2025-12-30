import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // لفتح الخريطة
import 'services/firebase_helper.dart';

class TechTrackingScreen extends StatelessWidget {
  const TechTrackingScreen({super.key});

  // دالة فتح الموقع في خرائط جوجل الخارجية
  void _openMap(double lat, double lng) async {
    final Uri googleMapsUrl = Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng");
    if (!await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication)) {
      // فشل الفتح
    }
  }

  String _formatTime(dynamic timestamp) {
    if (timestamp == null) return "غير معروف";
    if (timestamp is Timestamp) {
      DateTime d = timestamp.toDate();
      // تنسيق الوقت (الساعة والدقيقة)
      return "${d.hour > 12 ? d.hour - 12 : d.hour}:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}";
    }
    return "";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("تتبع الفنيين 📍"), backgroundColor: Colors.teal),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseHelper().getTechniciansLocations(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          var docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text("لا يوجد فنيين مسجلين"));

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;

              String name = data['name'] ?? "فني";
              double? lat = data['last_lat'];
              double? lng = data['last_lng'];
              var lastSeen = data['last_seen'];

              bool hasLocation = lat != null && lng != null;

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: hasLocation ? Colors.green[100] : Colors.grey[200],
                    child: Icon(Icons.person_pin_circle, color: hasLocation ? Colors.green : Colors.grey),
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(hasLocation
                      ? "آخر ظهور: ${_formatTime(lastSeen)}"
                      : "الموقع غير متوفر بعد"),
                  trailing: hasLocation
                      ? ElevatedButton.icon(
                    onPressed: () => _openMap(lat, lng),
                    icon: const Icon(Icons.map, size: 16),
                    label: const Text("الموقع"),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                  )
                      : const SizedBox(), // لا شيء إذا لم يكن هناك موقع
                ),
              );
            },
          );
        },
      ),
    );
  }
}