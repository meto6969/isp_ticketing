import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'ticket_detail_screen.dart';
import 'user_manager.dart'; // للتحقق من الصلاحيات

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _searchQuery = "";

  // متغيرات الفلترة (للمدير)
  String? _selectedTech;
  DateTime? _selectedDate;

  final List<String> technicians = [
    'مرتضى محمد', 'محمود عامر', 'مصطفى سعيد', 'خضر سعدي', 'يوسف كريم',
    'عبدالله قاسم', 'مؤمن محمد', 'حسن عبد', 'مؤمل عباس', 'احمد فلاح',
  ];

  void _pickDate() async {
    DateTime? picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2023),
        lastDate: DateTime(2030)
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  void _clearFilters() {
    setState(() {
      _selectedTech = null;
      _selectedDate = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("سجل الأرشيف"),
        backgroundColor: Colors.blueGrey,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                // ✅ 1. تحديث النص التوضيحي ليشمل رقم التذكرة
                hintText: "بحث باسم المشترك أو رقم التذكرة...",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
              },
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // >>> شريط الفلترة (يظهر للمدير فقط) <<<
          if (UserManager.isAdmin)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              color: Colors.grey[200],
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _selectedTech,
                      hint: const Text("كل الفنيين", style: TextStyle(fontSize: 14)),
                      underline: Container(),
                      items: technicians.map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 14)))).toList(),
                      onChanged: (v) => setState(() => _selectedTech = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(5)),
                      child: Row(children: [const Icon(Icons.calendar_today, size: 16, color: Colors.blueGrey), const SizedBox(width: 5), Text(_selectedDate == null ? "التاريخ" : "${_selectedDate!.day}/${_selectedDate!.month}", style: const TextStyle(fontSize: 14))]),
                    ),
                  ),
                  if (_selectedTech != null || _selectedDate != null)
                    IconButton(onPressed: _clearFilters, icon: const Icon(Icons.filter_alt_off, color: Colors.red), tooltip: "إلغاء الفلتر"),
                ],
              ),
            ),

          // >>> قائمة التذاكر <<<
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('tickets')
                  .orderBy('dateCreated', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                var docs = snapshot.data!.docs;

                // >>> منطق الفلترة الشامل <<<
                var historyDocs = docs.where((doc) {
                  var data = doc.data() as Map<String, dynamic>;
                  String status = data['status'] ?? '';
                  String name = data['customerName'] ?? '';
                  String tech = data['technician'] ?? '';
                  String ticketId = doc.id; // ✅ نحصل على رقم التذكرة

                  // 1. شرط الأرشفة (فقط المنتهي والملغي والمؤجل)
                  bool isArchived = status == 'Done' || status == 'Canceled' || status == 'Postponed';
                  if (!isArchived) return false;

                  // 2. شرط الفني (إذا لم يكن مديراً، يرى نفسه فقط)
                  if (!UserManager.isAdmin) {
                    if (tech != UserManager.myNameArabic) return false;
                  }

                  // 3. فلاتر المدير (الاسم والتاريخ)
                  if (UserManager.isAdmin) {
                    if (_selectedTech != null && tech != _selectedTech) return false;

                    if (_selectedDate != null) {
                      Timestamp? ts = data['dateCreated'];
                      if (ts != null) {
                        DateTime dt = ts.toDate();
                        bool sameDay = dt.year == _selectedDate!.year && dt.month == _selectedDate!.month && dt.day == _selectedDate!.day;
                        if (!sameDay) return false;
                      }
                    }
                  }

                  // 4. ✅✅ شرط البحث المحدث (الاسم أو رقم التذكرة) ✅✅
                  if (_searchQuery.isNotEmpty) {
                    bool matchName = name.contains(_searchQuery);
                    bool matchId = ticketId.contains(_searchQuery);

                    if (!matchName && !matchId) return false; // إذا لم يطابق الاسم ولا الرقم، استبعده
                  }

                  return true;
                }).toList();

                if (historyDocs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.history, size: 80, color: Colors.grey[300]),
                        const Text("لا يوجد سجل مطابق", style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: historyDocs.length,
                  itemBuilder: (context, index) {
                    var data = historyDocs[index].data() as Map<String, dynamic>;
                    String status = data['status'];
                    String ticketId = historyDocs[index].id;

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _getStatusColor(status).withOpacity(0.2),
                          child: Icon(_getStatusIcon(status), color: _getStatusColor(status)),
                        ),
                        // عرض رقم التذكرة بجانب الاسم للتوضيح
                        title: Row(
                          children: [
                            Text(data['customerName'] ?? "بدون اسم", style: const TextStyle(fontWeight: FontWeight.bold)),
                            const Spacer(),
                            Text("#${ticketId.substring(0, 5)}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("${data['operationType'] ?? '-'} | ${data['address'] ?? ''}"),
                            if (UserManager.isAdmin && data['technician'] != null)
                              Text("بواسطة: ${data['technician']}", style: TextStyle(color: Colors.blueGrey[700], fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(status == 'Done' ? "تم الإنجاز" : (status == 'Canceled' ? "ملغي" : "مؤجل"),
                                style: TextStyle(color: _getStatusColor(status), fontWeight: FontWeight.bold, fontSize: 12)),
                            Text(_formatDate(data['dateCreated']), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                        onTap: () {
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
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    if (status == 'Done') return Colors.green;
    if (status == 'Canceled') return Colors.red;
    return Colors.purple; // للمؤجل
  }

  IconData _getStatusIcon(String status) {
    if (status == 'Done') return Icons.check_circle;
    if (status == 'Canceled') return Icons.cancel;
    return Icons.watch_later;
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return "";
    if (timestamp is Timestamp) {
      DateTime date = timestamp.toDate();
      return "${date.day}/${date.month}";
    }
    return "";
  }
}