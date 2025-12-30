import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'user_manager.dart';
import 'main.dart';
import 'services/firebase_helper.dart';

// ✅ استدعاء الصفحات الحقيقية (يجب أن تكون في الأعلى)
import 'history_screen.dart';
import 'admin_material_screen.dart';
import 'stock_management_screen.dart';
import 'manage_employees_screen.dart';
import 'login_screen.dart';
import 'financial_screen.dart';

// --- الكلاسات المؤقتة (لأي صفحة لم تنشئها بعد) ---
class TechTrackingScreen extends StatelessWidget { const TechTrackingScreen({super.key}); @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text("تتبع الفنيين")), body: const Center(child: Text("قريباً..."))); }
class FinancialScreen extends StatelessWidget { const FinancialScreen({super.key}); @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text("المالية")), body: const Center(child: Text("قريباً..."))); }


class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    await UserManager.logout();

    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  String _getEmail() {
    final user = FirebaseAuth.instance.currentUser;
    return user?.email ?? "مستخدم";
  }

  List<Map<String, dynamic>> _getTop3Technicians(List<QueryDocumentSnapshot> allDocs) {
    DateTime now = DateTime.now();
    var thisMonthDocs = allDocs.where((d) {
      var data = d.data() as Map<String, dynamic>;
      if (data['status'] != 'Done' || data['closedAt'] == null) return false;
      try {
        DateTime closedDate = DateTime.parse(data['closedAt']);
        return closedDate.month == now.month && closedDate.year == now.year;
      } catch (e) { return false; }
    }).toList();

    if (thisMonthDocs.isEmpty) return [];

    Map<String, int> techCounts = {};
    for (var doc in thisMonthDocs) {
      var data = doc.data() as Map<String, dynamic>;
      String techName = data['technician'] ?? "غير محدد";
      techCounts[techName] = (techCounts[techName] ?? 0) + 1;
    }

    var sortedEntries = techCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return sortedEntries.take(3).map((e) => {'name': e.key, 'count': e.value}).toList();
  }

  @override
  Widget build(BuildContext context) {
    bool isAdmin = UserManager.isAdmin;
    final primaryColor = isAdmin ? Colors.teal : Colors.blueAccent;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("الملف الشخصي", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // 1. بطاقة المعلومات الشخصية
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: primaryColor.withOpacity(0.1),
                        child: Icon(Icons.person, size: 40, color: primaryColor),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(UserManager.myNameArabic.isNotEmpty ? UserManager.myNameArabic : _getEmail(),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20)
                              ),
                              child: Text(isAdmin ? "مدير النظام" : "فني ميداني",
                                  style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                // 2. لوحة الشرف (للمدير فقط)
                if (isAdmin)
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('tickets').snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const SizedBox();
                      var topTechs = _getTop3Technicians(snapshot.data!.docs);
                      if (topTechs.isEmpty) return const SizedBox();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 25),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Colors.amber.shade50, Colors.white]),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(children: [Icon(Icons.emoji_events, color: Colors.amber), SizedBox(width: 10), Text("أفضل الفنيين (هذا الشهر)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))]),
                            const SizedBox(height: 15),
                            Wrap(
                              spacing: 10, runSpacing: 10,
                              children: List.generate(topTechs.length, (i) => Container(
                                width: 200,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)]),
                                child: Row(children: [
                                  _getRankIcon(i), const SizedBox(width: 10),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(topTechs[i]['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), Text("${topTechs[i]['count']} تذكرة", style: const TextStyle(fontSize: 11, color: Colors.grey))]))
                                ]),
                              )),
                            )
                          ],
                        ),
                      );
                    },
                  ),

                // 3. شبكة الخدمات ولوحة التحكم (المتجاوبة)
                LayoutBuilder(
                  builder: (context, constraints) {
                    int crossAxisCount = constraints.maxWidth > 700 ? 2 : 1;
                    double aspectRatio = constraints.maxWidth > 700 ? 3.5 : 4.5;

                    return GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 15,
                      mainAxisSpacing: 15,
                      childAspectRatio: aspectRatio,
                      children: [
                        // ✅ استدعاء صفحة الأرشيف الجديدة
                        _buildMenuCard(context, "سجل الأرشيف", Icons.history, Colors.blueGrey, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen()))),

                        if (!isAdmin)
                          _buildMenuCard(context, "تحديث موقعي", Icons.my_location, Colors.orange, () async {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("جاري تحديث الموقع...")));
                            await FirebaseHelper().updateMyLocation();
                            if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم التحديث"), backgroundColor: Colors.green));
                          }),

                        if (isAdmin) ...[
                          _buildMenuCard(context, "الحسابات المالية", Icons.monetization_on, Colors.green, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FinancialScreen()))),
                          _buildMenuCard(context, "المخزن والجرد", Icons.inventory_2, Colors.brown, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockManagementScreen()))),
                          _buildMenuCard(context, "تتبع الفنيين", Icons.location_on, Colors.teal, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TechTrackingScreen()))),
                          _buildMenuCard(context, "طلبات المواد", Icons.assignment, Colors.indigo, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminMaterialScreen()))),
                          _buildMenuCard(context, "إدارة الموظفين", Icons.people_alt, Colors.purple, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageEmployeesScreen()))),
                        ],
                      ],
                    );
                  },
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: () => _logout(context),
                    icon: const Icon(Icons.logout, color: Colors.red),
                    label: const Text("تسجيل الخروج", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 15),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _getRankIcon(int index) {
    Color bg = index == 0 ? const Color(0xFFFFD700) : (index == 1 ? const Color(0xFFC0C0C0) : const Color(0xFFCD7F32));
    return CircleAvatar(radius: 12, backgroundColor: bg, child: Text("${index + 1}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)));
  }
}