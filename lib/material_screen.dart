import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/firebase_helper.dart';
import 'services/stock_manager.dart';
import 'user_manager.dart';

class MaterialScreen extends StatefulWidget {
  const MaterialScreen({super.key});

  @override
  State<MaterialScreen> createState() => _MaterialScreenState();
}

class _MaterialScreenState extends State<MaterialScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool isAdmin = false;

  // متحكمات الإرجاع العام
  final _returnCableCtrl = TextEditingController();
  final _returnOnuCtrl = TextEditingController();
  final _returnRouterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    isAdmin = UserManager.isAdmin;
  }

  // --- نافذة طلب مواد (النسخة الذكية المتصلة بالمخزن) ---
  void _showRequestDialog() {
    showDialog(
      context: context,
      builder: (ctx) => const RequestMaterialDialog(), // ✅ استدعاء الويدجت الجديد المطور
    );
  }

  // --- نافذة الإرجاع العام (تخصم من الرصيد الحي) ---
  void _showGlobalReturnDialog(int currentC, int currentO, int currentR) {
    _returnCableCtrl.clear(); _returnOnuCtrl.clear(); _returnRouterCtrl.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("إرجاع مواد للمخزن ↩️"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                color: Colors.blue[50],
                child: Text("رصيدك الحالي: كيبل ${currentC}م | ONU $currentO | راوتر $currentR", style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 15),
              _buildSimpleQtyField(_returnCableCtrl, "طول الكيبل المرجع (متر)", Icons.electrical_services),
              const SizedBox(height: 10),
              _buildSimpleQtyField(_returnOnuCtrl, "عدد ONU المرجع", Icons.router_outlined),
              const SizedBox(height: 10),
              _buildSimpleQtyField(_returnRouterCtrl, "عدد الراوترات المرجعة", Icons.wifi),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            onPressed: () async {
              int c = int.tryParse(_returnCableCtrl.text) ?? 0;
              int o = int.tryParse(_returnOnuCtrl.text) ?? 0;
              int r = int.tryParse(_returnRouterCtrl.text) ?? 0;

              if (c > 0 || o > 0 || r > 0) {
                // خصم من المخزن
                bool success = await StockManager().deductStock(UserManager.myId, c, o, r);

                if (success) {
                  // إرجاع للمخزن الرئيسي
                  await StockManager().returnToWarehouse(UserManager.myId, c, o, r);

                  // تسجيل عملية الإرجاع في الهستوري
                  await FirebaseHelper().requestMaterial(
                      "إرجاع يدوي", "إرجاع فائض للمخزن", "تم الإرجاع في نهاية الدوام",
                      extraData: {
                        'status': 'Returned',
                        'returned_cable': c, 'returned_onu': o, 'returned_router': r
                      }
                  );
                  if(!mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم الإرجاع وتحديث الرصيد ✅"), backgroundColor: Colors.green));
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("رصيدك الحالي أقل من الكمية المدخلة!"), backgroundColor: Colors.red));
                }
              }
            },
            child: const Text("تأكيد الإرجاع"),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("لوحة المواد والعهد 📦"),
        backgroundColor: Colors.indigo,
        bottom: TabBar(controller: _tabController, tabs: const [Tab(text: "الرصيد الحالي"), Tab(text: "سجل الطلبات")]),
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _showRequestDialog, backgroundColor: Colors.indigo, icon: const Icon(Icons.add_shopping_cart), label: const Text("طلب مواد")),
      body: TabBarView(
        controller: _tabController,
        children: [
          // التبويب الأول: الرصيد الحي
          _buildLiveStockDashboard(),
          // التبويب الثاني: سجل الطلبات
          _buildRequestHistory(),
        ],
      ),
    );
  }

  // --- بناء لوحة الرصيد الحي ---
  Widget _buildLiveStockDashboard() {
    return StreamBuilder<DocumentSnapshot>(
      stream: StockManager().getMyStockStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

        int currentCable = 0, currentOnu = 0, currentRouter = 0;
        if (snapshot.hasData && snapshot.data!.exists) {
          var data = snapshot.data!.data() as Map<String, dynamic>;
          currentCable = data['cable_stock'] ?? 0;
          currentOnu = data['onu_stock'] ?? 0;
          currentRouter = data['router_stock'] ?? 0;
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text("📦 ما في عهدتك الآن (جاهز للاستخدام)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo)),
                      const Divider(height: 30),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildBigStat("الكيبل", "$currentCable م", Icons.electrical_services, Colors.orange),
                          _buildBigStat("ONU", "$currentOnu", Icons.router_outlined, Colors.blue),
                          _buildBigStat("راوتر", "$currentRouter", Icons.wifi, Colors.purple),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: (currentCable > 0 || currentOnu > 0 || currentRouter > 0)
                    ? () => _showGlobalReturnDialog(currentCable, currentOnu, currentRouter)
                    : null,
                icon: const Icon(Icons.assignment_return),
                label: const Text("تسليم العهدة / إرجاع للمخزن"),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)
                ),
              ),
              const SizedBox(height: 30),
              const Text("💡 ملاحظة:", style: TextStyle(fontWeight: FontWeight.bold)),
              const Text("• هذا الرصيد ينقص تلقائياً عند إغلاق التذاكر.\n• استخدم زر الإرجاع في نهاية الدوام لتسليم ما تبقى.", style: TextStyle(color: Colors.grey)),
            ],
          ),
        );
      },
    );
  }

  // --- بناء سجل الطلبات ---
  Widget _buildRequestHistory() {
    return StreamBuilder<QuerySnapshot>(
      stream: isAdmin ? FirebaseHelper().getAllMaterialRequests() : FirebaseHelper().getMyMaterialRequests(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        var docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text("لا توجد سجلات"));

        return ListView.builder(
          padding: const EdgeInsets.all(10),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            var data = docs[index].data() as Map<String, dynamic>;
            String status = data['status'] ?? 'Pending';

            Color statusColor = Colors.grey;
            String statusText = status;
            if (status == 'Approved') { statusColor = Colors.green; statusText = "تم الاستلام"; }
            if (status == 'Pending') { statusColor = Colors.orange; statusText = "انتظار"; }
            if (status == 'Returned') { statusColor = Colors.blue; statusText = "مُرجع للمخزن"; }
            if (status == 'Rejected') { statusColor = Colors.red; statusText = "مرفوض"; }

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: statusColor.withOpacity(0.1), child: Icon(Icons.history, color: statusColor)),
                title: Text(statusText, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold)),
                subtitle: Text(_formatDate(data['dateRequested'] ?? data['returned_date'])),
                trailing: (status == 'Pending' && !isAdmin)
                    ? IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => FirebaseHelper().deleteMaterialRequest(docs[index].id))
                    : null,
                onTap: () {
                  showDialog(context: context, builder: (ctx) => AlertDialog(
                    title: const Text("تفاصيل السجل"),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if(data['cables']!=null) Text("الكيبل: ${data['cables']}"),
                        if(data['devices']!=null) Text("الأجهزة: ${data['devices']}"),
                        if(data['returned_cable']!=null) Text("المرجع: ك ${data['returned_cable']} | O ${data['returned_onu']} | R ${data['returned_router']}"),
                        if(data['admin_notes']!=null) ...[const Divider(), Text("ملاحظة الإدارة: ${data['admin_notes']}", style: const TextStyle(color: Colors.red))],
                      ],
                    ),
                    actions: [TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text("إغلاق"))],
                  ));
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBigStat(String label, String value, IconData icon, Color color) {
    return Column(children: [Icon(icon, color: color, size: 30), const SizedBox(height: 5), Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)), Text(label, style: const TextStyle(color: Colors.grey))]);
  }

  Widget _buildSimpleQtyField(TextEditingController c, String l, IconData i) => TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: l, prefixIcon: Icon(i), border: const OutlineInputBorder(), isDense: true));

  String _formatDate(dynamic timestamp) { if (timestamp is Timestamp) { DateTime d = timestamp.toDate(); return "${d.day}/${d.month} ${d.hour}:${d.minute}"; } return ""; }
}

// ==========================================
// 🛠️ ويدجت نافذة الطلب الذكية (المطورة) - هذا هو الجزء الجديد 🌟
// ==========================================
class RequestMaterialDialog extends StatefulWidget {
  const RequestMaterialDialog({super.key});

  @override
  State<RequestMaterialDialog> createState() => _RequestMaterialDialogState();
}

class _RequestMaterialDialogState extends State<RequestMaterialDialog> {
  // سلة الطلبات (ما اختاره الفني)
  final List<Map<String, dynamic>> _selectedItems = [];
  final TextEditingController _notesController = TextEditingController();

  // متغيرات لتخزين الاختيارات المؤقتة
  String? _selectedCableId;
  int _selectedCableQty = 1;

  String? _selectedOnuId;
  int _selectedOnuQty = 1;

  String? _selectedRouterId;
  int _selectedRouterQty = 1;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: StockManager().getWarehouseItemsStream(), // جلب مواد المخزن
      builder: (context, snapshot) {
        if (snapshot.hasError) return const AlertDialog(title: Text("خطأ في التحميل"));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

        var docs = snapshot.data!.docs;

        // تصنيف المواد حسب النوع لملء القوائم المنسدلة
        var cables = docs.where((d) => d['category'] == 'cables').toList();
        var onus = docs.where((d) => d['category'] == 'onus').toList();
        var routers = docs.where((d) => d['category'] == 'routers').toList();

        return AlertDialog(
          title: const Text("📝 طلب مواد من المخزن", style: TextStyle(color: Colors.indigo)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("اختر المواد المتوفرة في المخزن وأضفها للقائمة (+):", style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 15),

                // 🔌 قسم الكيبلات
                if (cables.isNotEmpty) ...[
                  const Text("🔌 الكيبلات المتوفرة", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.brown)),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: _selectedCableId,
                          isExpanded: true,
                          hint: const Text("اختر نوع البكرة"),
                          items: cables.map((doc) {
                            var data = doc.data() as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: doc.id,
                              child: Text("${data['name']} (متوفر: ${data['quantity']})", style: const TextStyle(fontSize: 12)),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedCableId = val),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        flex: 1,
                        child: _buildQtyField((val) => _selectedCableQty = val),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: Colors.green),
                        onPressed: () => _addItemToCart(cables, _selectedCableId, _selectedCableQty, 'cables'),
                      )
                    ],
                  ),
                  const Divider(),
                ],

                // 📟 قسم ONU
                if (onus.isNotEmpty) ...[
                  const Text("📟 أجهزة ONU المتوفرة", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: _selectedOnuId,
                          isExpanded: true,
                          hint: const Text("اختر الجهاز"),
                          items: onus.map((doc) {
                            var data = doc.data() as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: doc.id,
                              child: Text("${data['name']} (متوفر: ${data['quantity']})", style: const TextStyle(fontSize: 12)),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedOnuId = val),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        flex: 1,
                        child: _buildQtyField((val) => _selectedOnuQty = val),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: Colors.green),
                        onPressed: () => _addItemToCart(onus, _selectedOnuId, _selectedOnuQty, 'onus'),
                      )
                    ],
                  ),
                  const Divider(),
                ],

                // 📡 قسم الراوترات
                if (routers.isNotEmpty) ...[
                  const Text("📡 الراوترات المتوفرة", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple)),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: _selectedRouterId,
                          isExpanded: true,
                          hint: const Text("اختر الراوتر"),
                          items: routers.map((doc) {
                            var data = doc.data() as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: doc.id,
                              child: Text("${data['name']} (متوفر: ${data['quantity']})", style: const TextStyle(fontSize: 12)),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedRouterId = val),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        flex: 1,
                        child: _buildQtyField((val) => _selectedRouterQty = val),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: Colors.green),
                        onPressed: () => _addItemToCart(routers, _selectedRouterId, _selectedRouterQty, 'routers'),
                      )
                    ],
                  ),
                  const Divider(),
                ],

                // 🛒 سلة المشتريات (ما تم اختياره)
                if (_selectedItems.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(5)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("🛒 المواد المطلوبة:", style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        ..._selectedItems.map((item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("• ${item['name']} (عدد ${item['qty']})", style: const TextStyle(fontSize: 13)),
                              InkWell(
                                onTap: () => setState(() => _selectedItems.remove(item)),
                                child: const Icon(Icons.close, size: 16, color: Colors.red),
                              )
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                TextField(
                  controller: _notesController,
                  decoration: const InputDecoration(labelText: "ملاحظات إضافية", prefixIcon: Icon(Icons.note), border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("إلغاء")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white),
              onPressed: _submitRequest,
              child: const Text("إرسال الطلب"),
            )
          ],
        );
      },
    );
  }

  // ودجت صغيرة لحقل العدد
  Widget _buildQtyField(Function(int) onChange) {
    return TextFormField(
      initialValue: "1",
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      decoration: const InputDecoration(labelText: "العدد", contentPadding: EdgeInsets.symmetric(horizontal: 5, vertical: 0)),
      onChanged: (val) => onChange(int.tryParse(val) ?? 1),
    );
  }

  // إضافة عنصر للسلة
  void _addItemToCart(List<QueryDocumentSnapshot> docs, String? selectedId, int qty, String category) {
    if (selectedId == null) return;

    var doc = docs.firstWhere((d) => d.id == selectedId);
    var data = doc.data() as Map<String, dynamic>;

    setState(() {
      _selectedItems.add({
        'id': doc.id,
        'name': data['name'],
        'category': category,
        'qty': qty,
        'value': data['value'] ?? 1, // قيمة الوحدة (للكيبل = طول البكرة)
      });

      // تصفير الاختيار بعد الإضافة
      if(category == 'cables') _selectedCableId = null;
      if(category == 'onus') _selectedOnuId = null;
      if(category == 'routers') _selectedRouterId = null;
    });
  }

  // إرسال الطلب النهائي
  void _submitRequest() async {
    if (_selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("السلة فارغة! اختر مواد أولاً"), backgroundColor: Colors.red));
      return;
    }

    // تجميع البيانات للحساب
    int totalCableMetric = 0;
    int totalOnuCount = 0;
    int totalRouterCount = 0;

    List<String> cableDetails = [];
    List<String> deviceDetails = [];

    for (var item in _selectedItems) {
      if (item['category'] == 'cables') {
        int meters = (item['qty'] as int) * (item['value'] as int); // عدد البكرات * طول البكرة
        totalCableMetric += meters;
        cableDetails.add("${item['name']} (${item['qty']} بكرة)");
      } else if (item['category'] == 'onus') {
        totalOnuCount += (item['qty'] as int);
        deviceDetails.add("ONU: ${item['name']} (${item['qty']})");
      } else if (item['category'] == 'routers') {
        totalRouterCount += (item['qty'] as int);
        deviceDetails.add("Router: ${item['name']} (${item['qty']})");
      }
    }

    // إرسال الطلب لقاعدة البيانات
    await FirebaseHelper().requestMaterial(
        cableDetails.join(" + "),
        deviceDetails.join("\n"),
        _notesController.text,
        extraData: {
          'req_cable': totalCableMetric,
          'req_onu': totalOnuCount,
          'req_router': totalRouterCount
        }
    );

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم إرسال الطلب بنجاح ✅"), backgroundColor: Colors.green));
  }
}