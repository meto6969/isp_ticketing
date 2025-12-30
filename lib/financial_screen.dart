import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FinancialScreen extends StatefulWidget {
  const FinancialScreen({super.key});

  @override
  State<FinancialScreen> createState() => _FinancialScreenState();
}

class _FinancialScreenState extends State<FinancialScreen> {
  // متغير للتحكم في الفلترة (افتراضياً: هذا الشهر)
  String _selectedPeriod = 'Month'; // القيم: 'All', 'Month', 'Today'

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text("الحسابات المالية 💰", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.teal,
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 1. شريط الفلترة العلوي
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildFilterBtn("الكل", 'All'),
                const SizedBox(width: 10),
                _buildFilterBtn("هذا الشهر", 'Month'),
                const SizedBox(width: 10),
                _buildFilterBtn("اليوم", 'Today'),
              ],
            ),
          ),

          // 2. عرض البيانات
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('tickets')
                  .where('status', isEqualTo: 'Done') // جلب المكتمل فقط
                  .orderBy('closedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState();
                }

                var docs = snapshot.data!.docs;

                // --- مرحلة الفلترة والعمليات الحسابية ---
                List<DocumentSnapshot> filteredDocs = _filterDocsByDate(docs);

                double totalRevenue = 0;
                double totalSubscription = 0;
                double totalExtra = 0;

                for (var doc in filteredDocs) {
                  var data = doc.data() as Map<String, dynamic>;
                  // قراءة الأرقام بأمان (سواء كانت نص أو رقم)
                  double sub = double.tryParse(data['subscriptionCost']?.toString() ?? '0') ?? 0;
                  double ext = double.tryParse(data['extra_cost']?.toString() ?? '0') ?? 0;

                  totalSubscription += sub;
                  totalExtra += ext;
                }
                totalRevenue = totalSubscription + totalExtra;

                if (filteredDocs.isEmpty) return _buildEmptyState();

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // --- بطاقة الرصيد الكلي (الخضراء) ---
                      Container(
                        padding: const EdgeInsets.all(25),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                              colors: [Colors.teal.shade800, Colors.teal.shade400],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: Colors.teal.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))],
                        ),
                        child: Column(
                          children: [
                            const Text("إجمالي الإيرادات (للفترة المحددة)", style: TextStyle(color: Colors.white70, fontSize: 14)),
                            const SizedBox(height: 10),
                            Text(
                              "${totalRevenue.toStringAsFixed(0)} د.ع",
                              style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                            ),
                            const Divider(color: Colors.white24, height: 30),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildMiniStat("الاشتراكات", totalSubscription, Icons.wifi),
                                _buildVertLine(),
                                _buildMiniStat("الإضافي/صيانة", totalExtra, Icons.build_circle),
                              ],
                            )
                          ],
                        ),
                      ),

                      const SizedBox(height: 25),

                      // عنوان القائمة
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("سجل العمليات", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: Colors.teal[50], borderRadius: BorderRadius.circular(10)),
                            child: Text("${filteredDocs.length} عملية", style: TextStyle(color: Colors.teal[800], fontWeight: FontWeight.bold, fontSize: 12)),
                          )
                        ],
                      ),
                      const SizedBox(height: 10),

                      // --- قائمة التفاصيل ---
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredDocs.length,
                        itemBuilder: (context, index) {
                          var data = filteredDocs[index].data() as Map<String, dynamic>;

                          double sub = double.tryParse(data['subscriptionCost']?.toString() ?? '0') ?? 0;
                          double ext = double.tryParse(data['extra_cost']?.toString() ?? '0') ?? 0;
                          double total = sub + ext;

                          String dateStr = _formatDate(data['closedAt']);
                          String customer = data['customerName'] ?? "بدون اسم";
                          String tech = data['closed_by'] ?? data['technician'] ?? "فني";

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 5)]),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                              leading: CircleAvatar(
                                backgroundColor: Colors.teal[50],
                                child: const Icon(Icons.attach_money, color: Colors.teal),
                              ),
                              title: Text(customer, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              subtitle: Text("$dateStr • بواسطة: $tech", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text("+ ${total.toStringAsFixed(0)}", style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 16)),
                                  Text("د.ع", style: TextStyle(fontSize: 10, color: Colors.grey[500])),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- دوال منطقية (Logic) ---

  // 1. فلترة القائمة حسب التاريخ المختار
  List<DocumentSnapshot> _filterDocsByDate(List<DocumentSnapshot> docs) {
    if (_selectedPeriod == 'All') return docs;

    DateTime now = DateTime.now();
    return docs.where((doc) {
      var data = doc.data() as Map<String, dynamic>;
      if (data['closedAt'] == null) return false;

      try {
        DateTime date = DateTime.parse(data['closedAt']);
        if (_selectedPeriod == 'Today') {
          return date.year == now.year && date.month == now.month && date.day == now.day;
        } else if (_selectedPeriod == 'Month') {
          return date.year == now.year && date.month == now.month;
        }
      } catch (e) { return false; }

      return true;
    }).toList();
  }

  // --- دوال التصميم (UI Helpers) ---

  Widget _buildEmptyState() {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.bar_chart, size: 80, color: Colors.grey[300]),
      const SizedBox(height: 10),
      Text("لا توجد بيانات مالية لهذه الفترة", style: TextStyle(color: Colors.grey[500]))
    ]));
  }

  Widget _buildFilterBtn(String label, String val) {
    bool isSelected = _selectedPeriod == val;
    return GestureDetector(
      onTap: () => setState(() => _selectedPeriod = val),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.teal : Colors.grey[100],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? Colors.teal : Colors.transparent),
        ),
        child: Text(label, style: TextStyle(color: isSelected ? Colors.white : Colors.grey[600], fontWeight: FontWeight.bold, fontSize: 13)),
      ),
    );
  }

  Widget _buildMiniStat(String label, double val, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 5),
        Text("${val.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
      ],
    );
  }

  Widget _buildVertLine() => Container(height: 40, width: 1, color: Colors.white24);

  String _formatDate(String? dateStr) {
    if (dateStr == null) return "";
    try {
      DateTime d = DateTime.parse(dateStr);
      return "${d.day}/${d.month}  ${d.hour > 12 ? d.hour - 12 : d.hour}:${d.minute.toString().padLeft(2,'0')}";
    } catch (e) { return ""; }
  }
}