import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/stock_manager.dart';

class StockManagementScreen extends StatefulWidget {
  const StockManagementScreen({super.key});

  @override
  State<StockManagementScreen> createState() => _StockManagementScreenState();
}

class _StockManagementScreenState extends State<StockManagementScreen> {
  final StockManager _stockManager = StockManager();

  // متغيرات البحث والفلترة
  String _searchQuery = "";
  String _selectedCategory = "All"; // القيم: All, cables, onus, routers

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // خلفية رمادية فاتحة عصرية
      appBar: AppBar(
        title: const Text("المخزن المركزي", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.teal[800],
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: ElevatedButton.icon(
              onPressed: _showSupplyDialog,
              icon: const Icon(Icons.add, size: 18),
              label: const Text("تغذية المخزن"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber[700],
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. ملخص سريع للأرقام (Header)
          _buildHeaderSummary(),

          // 2. أدوات البحث والفلترة
          _buildSearchAndFilters(),

          // 3. قائمة المواد
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _stockManager.getWarehouseItemsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState();
                }

                var docs = snapshot.data!.docs;

                // --- تطبيق الفلترة والبحث ---
                var filteredDocs = docs.where((doc) {
                  var data = doc.data() as Map<String, dynamic>;
                  String name = (data['name'] ?? '').toString().toLowerCase();
                  String category = data['category'] ?? '';

                  // فلترة القسم
                  if (_selectedCategory != "All" && category != _selectedCategory) return false;

                  // فلترة البحث
                  if (_searchQuery.isNotEmpty && !name.contains(_searchQuery.toLowerCase())) return false;

                  return true;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return const Center(child: Text("لا توجد نتائج مطابقة", style: TextStyle(color: Colors.grey)));
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    return _buildStockItemCard(filteredDocs[index]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- تصميم الهيدر (الملخص) ---
  Widget _buildHeaderSummary() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.teal[800],
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: StreamBuilder<DocumentSnapshot>(
        stream: _stockManager.getMainWarehouseStream(),
        builder: (context, snapshot) {
          int cableCount = 0, onuCount = 0, routerCount = 0;
          if (snapshot.hasData && snapshot.data!.exists) {
            var data = snapshot.data!.data() as Map<String, dynamic>;
            cableCount = data['cable_count'] ?? 0;
            onuCount = data['onu_count'] ?? 0;
            routerCount = data['router_count'] ?? 0;
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSummaryItem("بكرات كيبل", "$cableCount", Icons.electrical_services),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildSummaryItem("أجهزة ONU", "$onuCount", Icons.router_outlined),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildSummaryItem("راوترات", "$routerCount", Icons.wifi),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSummaryItem(String label, String val, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.amber, size: 24),
        const SizedBox(height: 5),
        Text(val, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Colors.white)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
      ],
    );
  }

  // --- شريط البحث والفلاتر ---
  Widget _buildSearchAndFilters() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      child: Column(
        children: [
          // حقل البحث
          TextField(
            decoration: InputDecoration(
              hintText: "بحث عن مادة...",
              prefixIcon: const Icon(Icons.search, color: Colors.grey),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
          const SizedBox(height: 10),
          // أزرار الفلترة
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip("الكل", "All"),
                const SizedBox(width: 8),
                _buildFilterChip("🔌 كيبلات", "cables"),
                const SizedBox(width: 8),
                _buildFilterChip("📟 ONU", "onus"),
                const SizedBox(width: 8),
                _buildFilterChip("📡 راوترات", "routers"),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    bool isSelected = _selectedCategory == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (bool selected) {
        setState(() => _selectedCategory = value);
      },
      selectedColor: Colors.teal,
      labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black87),
      backgroundColor: Colors.white,
    );
  }

  // --- تصميم بطاقة المادة ---
  Widget _buildStockItemCard(DocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String category = data['category'] ?? '';
    String name = data['name'] ?? 'غير معروف';
    int qty = data['quantity'] ?? 0;
    int val = data['value'] ?? 0; // القيمة أو الطول

    IconData icon; Color color; String subtitle;

    if (category == 'cables') {
      icon = Icons.electrical_services; color = Colors.orange;
      subtitle = "$val م/بكرة";
    } else if (category == 'onus') {
      icon = Icons.router; color = Colors.blue;
      subtitle = "جهاز بصري";
    } else {
      icon = Icons.wifi; color = Colors.purple;
      subtitle = "لاسلكي";
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 5, offset: const Offset(0, 2))],
        border: Border(right: BorderSide(color: qty > 0 ? color : Colors.red, width: 4)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.1),
          child: Icon(icon, color: color),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Row(
          children: [
            Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            if (qty == 0)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: Colors.red[50], borderRadius: BorderRadius.circular(4)),
                child: const Text("نفاد الكمية!", style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
              )
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text("$qty", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: qty > 0 ? Colors.black87 : Colors.red)),
                const Text("العدد", style: TextStyle(fontSize: 10, color: Colors.grey)),
              ],
            ),
            const SizedBox(width: 10),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _confirmDelete(doc.id, name, category, qty, val),
            ),
          ],
        ),
      ),
    );
  }

  // --- حالة فارغة ---
  Widget _buildEmptyState() {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey[300]),
      const SizedBox(height: 10),
      Text("المخزن فارغ، أضف مواد جديدة", style: TextStyle(color: Colors.grey[500], fontSize: 16))
    ]));
  }

  // --- دالة الحذف ---
  void _confirmDelete(String docId, String title, String category, int qty, int value) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("حذف مادة 🗑️"),
        content: Text("هل أنت متأكد من حذف ($title)؟\nسيتم خصم العدد من الإجمالي العام."),
        actions: [
          TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text("تراجع")),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: () async {
                await _stockManager.deleteItem(docId, category, qty, value);
                if(mounted) Navigator.pop(ctx);
              },
              child: const Text("حذف نهائي")
          ),
        ],
      ),
    );
  }

  // --- نافذة الإضافة المتقدمة (الديناميكية) ---
  void _showSupplyDialog() {
    // تعريف الصفوف المبدئية
    List<Map<String, TextEditingController>> cableRows = [{'len': TextEditingController(), 'qty': TextEditingController(text: '1')}];
    List<Map<String, TextEditingController>> onuRows = [{'type': TextEditingController(), 'qty': TextEditingController(text: '1')}];
    List<Map<String, TextEditingController>> routerRows = [{'type': TextEditingController(), 'qty': TextEditingController(text: '1')}];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              title: const Row(children: [Icon(Icons.add_shopping_cart, color: Colors.teal), SizedBox(width: 10), Text("إضافة بضاعة جديدة")]),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- قسم الكيبل ---
                      _buildSectionHeader("🔌 بكرات الكيبل"),
                      ...List.generate(cableRows.length, (index) => _buildDynamicRow(
                          index, cableRows, "طول البكرة (م)", "العدد",
                          isNumber1: true, hint1: "305",
                          onRemove: () => setStateDialog(() => cableRows.removeAt(index))
                      )),
                      _buildAddButton("إضافة قياس آخر", () => setStateDialog(() => cableRows.add({'len': TextEditingController(), 'qty': TextEditingController(text: '1')}))),

                      const Divider(thickness: 1.5, height: 30),

                      // --- قسم ONU ---
                      _buildSectionHeader("📟 أجهزة ONU"),
                      ...List.generate(onuRows.length, (index) => _buildDynamicRow(
                          index, onuRows, "الموديل", "العدد",
                          isNumber1: false, hint1: "Huawei",
                          onRemove: () => setStateDialog(() => onuRows.removeAt(index))
                      )),
                      _buildAddButton("إضافة نوع آخر", () => setStateDialog(() => onuRows.add({'type': TextEditingController(), 'qty': TextEditingController(text: '1')}))),

                      const Divider(thickness: 1.5, height: 30),

                      // --- قسم الراوتر ---
                      _buildSectionHeader("📡 الراوترات"),
                      ...List.generate(routerRows.length, (index) => _buildDynamicRow(
                          index, routerRows, "الموديل", "العدد",
                          isNumber1: false, hint1: "Tenda",
                          onRemove: () => setStateDialog(() => routerRows.removeAt(index))
                      )),
                      _buildAddButton("إضافة نوع آخر", () => setStateDialog(() => routerRows.add({'type': TextEditingController(), 'qty': TextEditingController(text: '1')}))),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text("حفظ وإضافة للمخزن"),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
                  onPressed: () async {
                    // منطق الحفظ (نفس القديم لأنه يعمل بشكل ممتاز)
                    for (var row in cableRows) {
                      String lenStr = row['len']!.text;
                      int qty = int.tryParse(row['qty']!.text) ?? 0;
                      if (lenStr.isNotEmpty && qty > 0) await _stockManager.addItemToWarehouse('cables', "${lenStr}م", qty, int.tryParse(lenStr) ?? 0);
                    }
                    for (var row in onuRows) {
                      String type = row['type']!.text;
                      int qty = int.tryParse(row['qty']!.text) ?? 0;
                      if (type.isNotEmpty && qty > 0) await _stockManager.addItemToWarehouse('onus', type, qty, 1);
                    }
                    for (var row in routerRows) {
                      String type = row['type']!.text;
                      int qty = int.tryParse(row['qty']!.text) ?? 0;
                      if (type.isNotEmpty && qty > 0) await _stockManager.addItemToWarehouse('routers', type, qty, 1);
                    }

                    if(mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تحديث المخزن بنجاح ✅"), backgroundColor: Colors.green));
                    }
                  },
                )
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSectionHeader(String title) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal[800], fontSize: 15)));

  Widget _buildAddButton(String label, VoidCallback onTap) => Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: onTap, icon: const Icon(Icons.add_circle_outline, size: 18), label: Text(label), style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact)));

  Widget _buildDynamicRow(int index, List<Map<String, TextEditingController>> list, String label1, String label2, {required bool isNumber1, String? hint1, required VoidCallback onRemove}) {
    var ctrl1 = list[index].containsKey('len') ? list[index]['len']! : list[index]['type']!;
    var ctrl2 = list[index]['qty']!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(children: [
        Expanded(flex: 2, child: TextField(controller: ctrl1, keyboardType: isNumber1 ? TextInputType.number : TextInputType.text, decoration: InputDecoration(labelText: label1, hintText: hint1, isDense: true, border: const OutlineInputBorder()))),
        const SizedBox(width: 8),
        Expanded(flex: 1, child: TextField(controller: ctrl2, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: const InputDecoration(labelText: "العدد", isDense: true, border: OutlineInputBorder()))),
        if (list.length > 1) IconButton(icon: const Icon(Icons.remove_circle, color: Colors.red), onPressed: onRemove, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
      ]),
    );
  }
}