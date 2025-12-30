import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/firebase_helper.dart';
import 'services/stock_manager.dart'; //

class AdminMaterialScreen extends StatefulWidget {
  const AdminMaterialScreen({super.key});

  @override
  State<AdminMaterialScreen> createState() => _AdminMaterialScreenState();
}

class _AdminMaterialScreenState extends State<AdminMaterialScreen> {

  // --- 1. نافذة التعديل والصرف ✏️ ---
  void _showEditDialog(String docId, Map<String, dynamic> data) {
    final cableCtrl = TextEditingController(text: data['req_cable']?.toString() ?? "0");
    final onuCtrl = TextEditingController(text: data['req_onu']?.toString() ?? "0");
    final routerCtrl = TextEditingController(text: data['req_router']?.toString() ?? "0");
    final notesCtrl = TextEditingController(text: data['notes'] ?? "");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("تعديل وصرف الطلب ✏️"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailsInfo(data),
              const Divider(),
              const Text("تعديل الكميات للموافقة عليها:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 10),

              _buildRowItem("🔌 كيبل (متر)", cableCtrl),
              _buildRowItem("📟 ONU (عدد)", onuCtrl),
              _buildRowItem("📡 راوتر (عدد)", routerCtrl),

              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: "ملاحظات الإدارة", border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            onPressed: () async {
              int c = int.tryParse(cableCtrl.text) ?? 0;
              int o = int.tryParse(onuCtrl.text) ?? 0;
              int r = int.tryParse(routerCtrl.text) ?? 0;

              String targetTechId = data['techId'] ?? "";
              if (targetTechId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("خطأ: لا يوجد معرف للفني صاحب الطلب!"), backgroundColor: Colors.red));
                return;
              }

              // محاولة النقل من المخزن الرئيسي
              try {
                await StockManager().transferToTechnician(targetTechId, c, o, r);

                // تحديث حالة الطلب
                await FirebaseHelper().updateMaterialRequest(
                    docId,
                    {
                      'status': 'Approved',
                      'approved_cable': c,
                      'approved_onu': o,
                      'approved_router': r,
                      'admin_notes': notesCtrl.text,
                      'approvalDate': FieldValue.serverTimestamp(),
                    }
                );

                if (!mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم الصرف والخصم من المخزن الرئيسي ✅"), backgroundColor: Colors.green));

              } catch (e) {
                // فشل النقل (الرصيد لا يكفي)
                showDialog(
                  context: context,
                  builder: (alertCtx) => AlertDialog(
                    title: const Text("خطأ في المخزن ⚠️"),
                    content: Text(e.toString()),
                    actions: [TextButton(onPressed: () => Navigator.pop(alertCtx), child: const Text("حسناً"))],
                  ),
                );
              }
            },
            child: const Text("موافق وصرف"),
          )
        ],
      ),
    );
  }

  // --- 2. نافذة الموافقة المباشرة ✅ ---
  void _showApproveDialog(String docId, String techName, Map<String, dynamic> data) {
    final cableCtrl = TextEditingController(text: data['req_cable']?.toString() ?? "0");
    final onuCtrl = TextEditingController(text: data['req_onu']?.toString() ?? "0");
    final routerCtrl = TextEditingController(text: data['req_router']?.toString() ?? "0");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("تأكيد صرف المواد ✅"),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("سيتم الخصم من المخزن الرئيسي وإضافته لـ: $techName", style: const TextStyle(fontSize: 13, color: Colors.indigo)),
              const SizedBox(height: 10),
              // _buildDetailsInfo(data),
              const SizedBox(height: 15),
              const Text("الكميات المعتمدة:", style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 5),
              _buildRowItem("🔌 كيبل (متر)", cableCtrl),
              _buildRowItem("📟 ONU", onuCtrl),
              _buildRowItem("📡 راوتر", routerCtrl),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            onPressed: () async {
              int c = int.tryParse(cableCtrl.text) ?? 0;
              int o = int.tryParse(onuCtrl.text) ?? 0;
              int r = int.tryParse(routerCtrl.text) ?? 0;

              String targetTechId = data['techId'] ?? "";
              if (targetTechId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("خطأ: لا يوجد معرف للفني!")));
                return;
              }

              // ✅ استخدام دالة النقل مع التحقق من الرصيد
              try {
                await StockManager().transferToTechnician(targetTechId, c, o, r);

                await FirebaseHelper().updateMaterialRequest(
                    docId,
                    {
                      'status': 'Approved',
                      'approved_cable': c,
                      'approved_onu': o,
                      'approved_router': r,
                      'approvalDate': FieldValue.serverTimestamp(),
                    }
                );

                if (!mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تمت العملية بنجاح ✅"), backgroundColor: Colors.green));

              } catch (e) {
                // عرض رسالة الخطأ القادمة من StockManager
                showDialog(
                  context: context,
                  builder: (alertCtx) => AlertDialog(
                    title: const Text("عفواً، الرصيد لا يكفي 🚫"),
                    content: Text(e.toString()),
                    actions: [TextButton(onPressed: () => Navigator.pop(alertCtx), child: const Text("فهمت"))],
                  ),
                );
              }
            },
            child: const Text("موافق وصرف"),
          )
        ],
      ),
    );
  }

  // --- 3. حذف الطلب 🗑️ ---
  void _deleteRequest(String docId, String status) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("حذف نهائي ⚠️"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("هل أنت متأكد من حذف هذا الطلب من السجل؟"),
            if (status == 'Approved')
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text("تنبيه: هذا الطلب 'تم صرفه'. حذفه من هنا لا يسترجع المواد للمخزن.", style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("تراجع")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              await FirebaseHelper().deleteMaterialRequest(docId);
              if(!mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم الحذف بنجاح")));
            },
            child: const Text("حذف"),
          )
        ],
      ),
    );
  }

  void _rejectRequest(String docId) async {
    await FirebaseHelper().updateMaterialStatus(docId, 'Rejected');
    if(!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم الرفض ❌"), backgroundColor: Colors.red));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("إدارة طلبات المخزن 📦"), backgroundColor: Colors.teal),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseHelper().getAllMaterialRequests(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          var docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text("لا توجد طلبات"));

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              String docId = docs[index].id;
              String status = data['status'] ?? 'Pending';

              // ألوان البطاقات حسب الحالة
              Color cardColor = Colors.white;
              if (status == 'Approved') cardColor = Colors.green[50]!;
              if (status == 'Rejected') cardColor = Colors.red[50]!;
              if (status == 'Returned') cardColor = Colors.blueGrey[50]!;

              return Card(
                color: cardColor,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      // --- الرأس: الاسم + التاريخ + أزرار التحكم ---
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(data['techName'] ?? "فني", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                Text(_formatDate(data['dateRequested']), style: const TextStyle(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                          ),

                          Row(
                            children: [
                              // زر التعديل يظهر دائماً
                              IconButton(
                                onPressed: () => _showEditDialog(docId, data),
                                icon: const Icon(Icons.edit, color: Colors.blue),
                                tooltip: "تعديل وصرف",
                              ),
                              IconButton(
                                onPressed: () => _deleteRequest(docId, status),
                                icon: const Icon(Icons.delete_forever, color: Colors.red),
                                tooltip: "حذف",
                              ),
                            ],
                          )
                        ],
                      ),
                      const Divider(),

                      // --- المحتوى (الأرقام) ---
                      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                        _itemCol("🔌 كيبل", "${data['req_cable'] ?? 0} م"),
                        _itemCol("📟 ONU", "${data['req_onu'] ?? 0}"),
                        _itemCol("📡 راوتر", "${data['req_router'] ?? 0}"),
                      ]),

                      const SizedBox(height: 8),

                      // عرض التفاصيل النصية
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(5)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (data['cables'] != null && data['cables'].toString().isNotEmpty)
                              Text("📝 ${data['cables']}", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo)),
                            if (data['devices'] != null && data['devices'].toString().isNotEmpty)
                              Text("📦 ${data['devices']}", style: const TextStyle(fontSize: 12, color: Colors.black87)),
                            if (data['notes'] != null && data['notes'].toString().isNotEmpty)
                              Text("💬 ${data['notes']}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 15),

                      // --- أزرار الإجراء (فقط للانتظار) ---
                      if (status == 'Pending') Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        ElevatedButton.icon(onPressed: () => _rejectRequest(docId), icon: const Icon(Icons.close, size: 16), label: const Text("رفض"), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white)),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(onPressed: () => _showApproveDialog(docId, data['techName']??"", data), icon: const Icon(Icons.check, size: 16), label: const Text("صرف"), style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white)),
                      ])
                      else
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _statusChip(status),
                        )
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

  // --- Widgets ---
  Widget _buildDetailsInfo(Map<String, dynamic> data) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("📋 تفاصيل الطلب:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue)),
          if(data['cables'] != null) Text("• ${data['cables']}", style: const TextStyle(fontSize: 12)),
          if(data['devices'] != null) Text("• ${data['devices']}", style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildRowItem(String label, TextEditingController qtyCtrl) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
          SizedBox(
            width: 80, height: 40,
            child: TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(contentPadding: EdgeInsets.zero, border: OutlineInputBorder()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    String label = status;
    Color color = Colors.grey;
    if (status == 'Approved') { label = "تم الصرف ✅"; color = Colors.green; }
    if (status == 'Rejected') { label = "مرفوض ❌"; color = Colors.red; }
    if (status == 'Returned') { label = "تم الإرجاع ↩️"; color = Colors.blueGrey; }

    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      backgroundColor: color,
      padding: EdgeInsets.zero,
    );
  }

  Widget _itemCol(String title, String val) => Column(children: [Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)), Text(val, style: const TextStyle(fontWeight: FontWeight.bold))]);
  String _formatDate(dynamic timestamp) { if (timestamp is Timestamp) { DateTime d = timestamp.toDate(); return "${d.day}/${d.month} ${d.hour}:${d.minute}"; } return ""; }
}