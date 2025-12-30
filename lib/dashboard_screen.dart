import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'user_manager.dart';

class DashboardScreen extends StatefulWidget {
  final Function(int) onNavigateToTickets;

  const DashboardScreen({super.key, required this.onNavigateToTickets});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = true;

  // متغيرات الإحصائيات (اليومية)
  double _todayIncome = 0;
  int _todayClosedTickets = 0;
  int _todayCableUsed = 0;
  int _todayRouterUsed = 0;
  int _todayOnuUsed = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    await _ensureUserDataLoaded();
    setState(() => _isLoading = true);

    try {
      Query query = FirebaseFirestore.instance.collection('tickets').where('status', isEqualTo: 'Done');

      if (!UserManager.isAdmin && UserManager.myNameArabic.isNotEmpty) {
        query = query.where('closed_by', isEqualTo: UserManager.myNameArabic);
      }

      var snapshot = await query.get();

      double income = 0;
      int count = 0;
      int cable = 0;
      int router = 0;
      int onu = 0;

      DateTime now = DateTime.now();
      String todayStr = "${now.year}-${now.month}-${now.day}";

      for (var doc in snapshot.docs) {
        var data = doc.data() as Map<String, dynamic>;
        if (data['closedAt'] != null) {
          DateTime closedDate = DateTime.parse(data['closedAt']);
          String closedStr = "${closedDate.year}-${closedDate.month}-${closedDate.day}";

          if (closedStr == todayStr) {
            count++;
            double sub = double.tryParse(data['subscriptionCost']?.toString() ?? '0') ?? 0;
            double extra = double.tryParse(data['extra_cost']?.toString() ?? '0') ?? 0;
            double received = double.tryParse(data['receivedAmount']?.toString() ?? '0') ?? 0;
            double discount = double.tryParse(data['discount']?.toString() ?? '0') ?? 0;

            if (data['operationType'] == 'تجديد') {
              income += (received - discount);
            } else {
              income += (sub + extra);
            }

            cable += int.tryParse(data['used_cable']?.toString() ?? '0') ?? 0;
            router += int.tryParse(data['used_router']?.toString() ?? '0') ?? 0;
            onu += int.tryParse(data['used_onu']?.toString() ?? '0') ?? 0;
          }
        }
      }

      if (mounted) {
        setState(() {
          _todayIncome = income;
          _todayClosedTickets = count;
          _todayCableUsed = cable;
          _todayRouterUsed = router;
          _todayOnuUsed = onu;
          _isLoading = false;
        });
      }

    } catch (e) {
      print("Error loading stats: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _ensureUserDataLoaded() async {
    if (UserManager.myNameArabic.isEmpty) {
      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        var userDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get();
        if (userDoc.exists) {
          var data = userDoc.data()!;
          UserManager.myNameArabic = data['name'] ?? '';
          UserManager.isAdmin = data['role'] == 'admin';
          UserManager.myId = userDoc.id;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("لوحة التحكم"),
        centerTitle: true,
        actions: [
          // تم حذف زر المخزن من هنا
          IconButton(onPressed: _loadDashboardData, icon: const Icon(Icons.refresh))
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
        builder: (context, constraints) {
          bool isDesktop = constraints.maxWidth > 900;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- قسم ملخص اليوم ---
                const Text("📊 ملخص اليوم", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.teal)),
                const SizedBox(height: 20),

                if (isDesktop)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: Row(children: [
                        _buildStatCard("الإيرادات", "${_todayIncome.toStringAsFixed(0)} د.ع", Icons.monetization_on, Colors.green),
                        const SizedBox(width: 15),
                        _buildStatCard("التذاكر المنجزة", "$_todayClosedTickets", Icons.check_circle, Colors.blue),
                      ])),
                      const SizedBox(width: 20),
                      Expanded(flex: 3, child: _buildMaterialSummaryContainer()),
                    ],
                  )
                else
                  Column(
                    children: [
                      Row(
                        children: [
                          _buildStatCard("الإيرادات", "${_todayIncome.toStringAsFixed(0)} د.ع", Icons.monetization_on, Colors.green),
                          const SizedBox(width: 10),
                          _buildStatCard("التذاكر المنجزة", "$_todayClosedTickets", Icons.check_circle, Colors.blue),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildMaterialSummaryContainer(),
                    ],
                  ),

                const SizedBox(height: 30),
                const Divider(thickness: 2),
                const SizedBox(height: 15),

                // --- قسم التنقل السريع ---
                const Text("📂 القوائم", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey)),
                const SizedBox(height: 20),

                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: isDesktop ? 5 : 2,
                  crossAxisSpacing: 15,
                  mainAxisSpacing: 15,
                  childAspectRatio: isDesktop ? 1.5 : 1.5,
                  children: [
                    _buildNavCard("الكل", Icons.list_alt, Colors.blueAccent, null, 0),
                    _buildNavCard("مفتوحة", Icons.new_releases_outlined, Colors.orange, "Open", 1),
                    _buildNavCard("قيد العمل", Icons.engineering_outlined, Colors.purple, "In Progress", 2),
                    _buildNavCard("ملغاة", Icons.cancel_outlined, Colors.red, "Canceled", 4),
                    _buildNavCard("مجدولة", Icons.alarm, Colors.teal, null, 6, isScheduledCollection: true),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- الودجات المساعدة (نفس السابق) ---
  Widget _buildMaterialSummaryContainer() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.orange.withOpacity(0.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("📦 استهلاك المواد اليوم:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 16)),
          const SizedBox(height: 15),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_buildMiniStat("كيبل", "$_todayCableUsed م"), _buildMiniStat("ONU", "$_todayOnuUsed"), _buildMiniStat("راوتر", "$_todayRouterUsed")]),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))]),
      child: Column(children: [Icon(icon, color: color, size: 35), const SizedBox(height: 10), Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)), const SizedBox(height: 5), Text(title, style: const TextStyle(fontSize: 14, color: Colors.grey))]),
    ));
  }

  Widget _buildMiniStat(String label, String val) => Column(children: [Text(val, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), const SizedBox(height: 5), Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey))]);

  Widget _buildNavCard(String title, IconData icon, Color color, String? status, int tabIndex, {bool isScheduledCollection = false}) {
    Query query;
    if (isScheduledCollection) { query = FirebaseFirestore.instance.collection('scheduled_tickets'); }
    else { query = FirebaseFirestore.instance.collection('tickets'); if (status != null) query = query.where('status', isEqualTo: status); }
    if (!UserManager.isAdmin && UserManager.myNameArabic.isNotEmpty) { query = query.where('technician', isEqualTo: UserManager.myNameArabic); }
    return InkWell(onTap: () => widget.onNavigateToTickets(tabIndex), borderRadius: BorderRadius.circular(16), child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3), width: 1.5), boxShadow: [BoxShadow(color: color.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2))]), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: color, size: 32), const SizedBox(height: 10), Text(title, style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 5), StreamBuilder<AggregateQuerySnapshot>(stream: query.count().get().asStream(), builder: (context, snapshot) { if (snapshot.connectionState == ConnectionState.waiting) return const SizedBox(); return Text("${snapshot.data?.count ?? 0}", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)); })])));
  }
}