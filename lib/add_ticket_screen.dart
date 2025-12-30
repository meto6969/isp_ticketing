import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/firebase_helper.dart';
import 'services/notification_helper.dart'; // تأكد من المسار

class AddTicketScreen extends StatefulWidget {
  const AddTicketScreen({super.key});
  @override
  State<AddTicketScreen> createState() => _AddTicketScreenState();
}

class _AddTicketScreenState extends State<AddTicketScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final descriptionController = TextEditingController();

  String? selectedType;
  String? selectedTech;
  DateTime? _scheduledDate;
  bool _isScheduledMode = false;

  // متغيرات التنبيه الذكي
  int _historyCount = 0;
  bool _isChecking = false;

  final List<String> operationTypes = ['تنصيب', 'صيانة', 'تجديد'];
  final List<String> technicians = [
    'مرتضى محمد', 'محمود عامر', 'مصطفى سعيد', 'خضر سعدي', 'يوسف كريم',
    'عبدالله قاسم', 'مؤمن محمد', 'حسن عبد', 'مؤمل عباس', 'احمد فلاح',
  ];

  // فحص سجل المشترك
  void _checkCustomerHistory() async {
    if (nameController.text.isEmpty) return;
    setState(() => _isChecking = true);
    int count = await FirebaseHelper().getCustomerHistoryCount(nameController.text.trim());
    setState(() {
      _historyCount = count;
      _isChecking = false;
    });
    if (count > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("وجدت $count تذكرة سابقة لهذا المشترك"),
        backgroundColor: count > 2 ? Colors.red : Colors.orange,
      ));
    }
  }

  void _pickDateTime() async {
    DateTime? date = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime.now(),
        lastDate: DateTime(2030)
    );
    if (date == null) return;

    TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0)
    );
    if (time == null) return;

    setState(() {
      _scheduledDate = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {

      if (_isScheduledMode && _scheduledDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("يجب تحديد موعد للتذكرة المجدولة!"), backgroundColor: Colors.red));
        return;
      }

      Map<String, dynamic> ticketData = {
        'customerName': nameController.text,
        'phone': phoneController.text,
        'address': addressController.text,
        'operationType': selectedType,
        'description': descriptionController.text,
        'status': 'Open',
        'dateCreated': Timestamp.now(),
        'scheduledDate': _scheduledDate != null ? Timestamp.fromDate(_scheduledDate!) : null,
      };

      if (_isScheduledMode) {
        // --- حالة التذكرة المجدولة ---
        await FirebaseHelper().addScheduledTicket(ticketData);
        if (_scheduledDate != null) {
          // جدولة تنبيه محلي للأدمن
          await NotificationHelper.scheduleNotification(
              DateTime.now().millisecond,
              "تذكرة مجدولة حان وقتها ⏰",
              "المشترك: ${nameController.text}",
              _scheduledDate!
          );
        }
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم حفظ التذكرة في السجل المجدول")));

      } else {
        // --- حالة التذكرة الفورية (إرسال للفني) ---
        ticketData['technician'] = selectedTech;

        // 1. الحفظ في فايربيس
        await FirebaseHelper().addTicket(ticketData);

        // 2. إرسال التنبيه (Push Notification) للفني 🔔
        if (selectedTech != null) {
          await NotificationHelper.sendPushNotification(selectedTech!, nameController.text);
        }

        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم إرسال التذكرة والتنبيه للفني ✅")));
      }

      if(!mounted) return;
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("إنشاء تذكرة")),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SwitchListTile(
              title: const Text("تذكرة مجدولة (مستقبلية)", style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text("تفعيل هذا الخيار يحفظ التذكرة بدون فني لوقت لاحق"),
              value: _isScheduledMode,
              activeColor: Colors.purple,
              onChanged: (val) {
                setState(() {
                  _isScheduledMode = val;
                  if (val) selectedTech = null;
                });
              },
            ),
            const Divider(),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: "اسم المشترك", border: OutlineInputBorder()),
                      validator: (v) => v!.isEmpty ? "مطلوب" : null
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  onPressed: _isChecking ? null : _checkCustomerHistory,
                  icon: _isChecking
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.history_edu),
                  tooltip: "فحص سجل المشترك",
                  style: IconButton.styleFrom(backgroundColor: Colors.indigo),
                )
              ],
            ),

            if (_historyCount > 0)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _historyCount > 2 ? Colors.red[50] : Colors.orange[50],
                  border: Border.all(color: _historyCount > 2 ? Colors.red : Colors.orange),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: _historyCount > 2 ? Colors.red : Colors.orange),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _historyCount > 2
                            ? "تنبيه: هذا المشترك لديه $_historyCount تذاكر خلال هذا الشهر! يرجى الانتباه."
                            : "ملاحظة: المشترك لديه $_historyCount تذكرة سابقة هذا الشهر.",
                        style: TextStyle(
                            color: _historyCount > 2 ? Colors.red[900] : Colors.orange[900],
                            fontWeight: FontWeight.bold
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 15),
            TextFormField(controller: phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "رقم الهاتف", border: OutlineInputBorder()), validator: (v) => v!.isEmpty ? "مطلوب" : null),
            const SizedBox(height: 15),
            TextFormField(controller: addressController, decoration: const InputDecoration(labelText: "العنوان (اختياري)", border: OutlineInputBorder())),
            const SizedBox(height: 15),

            InkWell(
              onTap: _pickDateTime,
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  border: Border.all(color: _scheduledDate == null && _isScheduledMode ? Colors.red : Colors.grey),
                  borderRadius: BorderRadius.circular(5),
                  color: _scheduledDate != null ? Colors.purple[50] : Colors.white,
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_month, color: _scheduledDate != null ? Colors.purple : Colors.grey),
                    const SizedBox(width: 10),
                    Text(
                      _scheduledDate == null
                          ? (_isScheduledMode ? "تحديد الموعد (مطلوب) *" : "تحديد موعد (اختياري)")
                          : "الموعد: ${_scheduledDate!.day}/${_scheduledDate!.month}  ${_scheduledDate!.hour}:${_scheduledDate!.minute}",
                      style: TextStyle(fontWeight: FontWeight.bold, color: _scheduledDate != null ? Colors.purple : Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 25),

            DropdownButtonFormField(
              value: selectedType,
              items: operationTypes.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => setState(() {selectedType = v; if (v != 'صيانة') descriptionController.clear();}),
              decoration: const InputDecoration(labelText: "نوع العملية", border: OutlineInputBorder(), prefixIcon: Icon(Icons.settings)),
              validator: (v) => v == null ? "اختر النوع" : null,
            ),

            if (selectedType == 'صيانة') ...[
              const SizedBox(height: 15),
              TextFormField(controller: descriptionController, maxLines: 3, decoration: const InputDecoration(labelText: "وصف العطل", border: OutlineInputBorder(), prefixIcon: Icon(Icons.warning_amber), filled: true, fillColor: Color(0xFFFFF8E1))),
            ],

            if (!_isScheduledMode) ...[
              const SizedBox(height: 15),
              DropdownButtonFormField(
                value: selectedTech,
                items: technicians.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (v) => setState(() => selectedTech = v),
                decoration: const InputDecoration(labelText: "اختر الفني المسؤول", border: OutlineInputBorder(), prefixIcon: Icon(Icons.person)),
                validator: (v) => v == null ? "يجب تحديد فني" : null,
              ),
            ],

            const SizedBox(height: 30),
            ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: _isScheduledMode ? Colors.purple : Colors.blue, foregroundColor: Colors.white),
                onPressed: _submit,
                child: Text(_isScheduledMode ? "حفظ في المجدولة" : "حفظ وإرسال للفني")
            )
          ],
        ),
      ),
    );
  }
}