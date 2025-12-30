import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/notification_helper.dart';
import 'dart:math';

class AddTicketDialog extends StatefulWidget {
  const AddTicketDialog({super.key});

  @override
  State<AddTicketDialog> createState() => _AddTicketDialogState();
}

class _AddTicketDialogState extends State<AddTicketDialog> {
  final _formKey = GlobalKey<FormState>();

  // المتحكمات
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // المتغيرات
  String? _selectedType;
  String? _selectedTech;
  DateTime? _scheduledDate;
  bool _isScheduledMode = false;
  bool _isLoading = false;
  int _historyCount = 0;
  bool _isChecking = false;

  final List<String> _operationTypes = ['صيانة', 'تنصيب', 'تجديد'];

  // قائمة الفنيين الثابتة
  final List<String> _techniciansList = [
    'مرتضى محمد', 'محمود عامر', 'مصطفى سعيد', 'خضر سعدي', 'يوسف كريم',
    'عبدالله قاسم', 'مؤمن محمد', 'حسن عبد', 'مؤمل عباس', 'احمد فلاح',
  ];

  String _generateRandomId() {
    return (Random().nextInt(900000) + 100000).toString();
  }

  void _checkHistory() async {
    if (_nameController.text.isEmpty) return;
    setState(() => _isChecking = true);
    try {
      var query = await FirebaseFirestore.instance.collection('tickets').where('customerName', isEqualTo: _nameController.text.trim()).count().get();
      if(mounted) setState(() { _historyCount = query.count ?? 0; _isChecking = false; });
    } catch(e) {
      if(mounted) setState(() => _isChecking = false);
    }
  }

  void _pickDate() async {
    DateTime initial = DateTime.now();
    DateTime? date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: initial,
        lastDate: DateTime(2030),
        builder: (context, child) => Theme(data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Colors.purple)), child: child!)
    );
    if (date == null) return;

    if (!mounted) return;
    TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0),
        builder: (context, child) => Theme(data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Colors.purple)), child: child!)
    );
    if (time == null) return;
    setState(() { _scheduledDate = DateTime(date.year, date.month, date.day, time.hour, time.minute); });
  }

  void _clearDate() {
    setState(() => _scheduledDate = null);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isScheduledMode && _scheduledDate == null) { _showMessage("يجب تحديد موعد للتذكرة المجدولة!", isError: true); return; }
    if (!_isScheduledMode && _selectedTech == null) { _showMessage("يجب اختيار الفني المسؤول!", isError: true); return; }

    setState(() => _isLoading = true);

    try {
      String customTicketId = _generateRandomId();

      Map<String, dynamic> ticketData = {
        'customerName': _nameController.text,
        'phone': _phoneController.text,
        'address': _addressController.text,
        'operationType': _selectedType,
        'description': _descController.text,
        'notes': _notesController.text,
        'status': 'Open',
        'dateCreated': DateTime.now().toString(),
        'createdAt': DateTime.now().toString(),
        'createdBy': 'Admin PC',
        'technician': _isScheduledMode ? null : _selectedTech,
        'scheduledDate': _scheduledDate?.toString(),
      };

      Future<void> saveOperation;
      if (_isScheduledMode) {
        saveOperation = FirebaseFirestore.instance.collection('scheduled_tickets').doc(customTicketId).set(ticketData);
      } else {
        saveOperation = FirebaseFirestore.instance.collection('tickets').doc(customTicketId).set(ticketData);
      }

      await saveOperation.timeout(const Duration(seconds: 5), onTimeout: () {
        print("انتهت مهلة الانتظار، سيتم الحفظ في الخلفية.");
      });

      // ✅✅ هنا التعديل: إرسال الإشعار وتخزينه في الفايربيس مباشرة ✅✅
      _sendNotificationToFirebase(customTicketId);

      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.pop(context);
        _showMessage(_isScheduledMode ? "تمت الجدولة (#$customTicketId)" : "تم الإرسال (#$customTicketId)", isError: false);
      }

    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("خطأ في الحفظ"),
            content: Text("حدثت مشكلة أثناء الحفظ:\n$e"),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("حسناً"))],
          ),
        );
      }
    }
  }

  // 🔥 دالة الإشعارات الجديدة والمضمونة 🔥
  void _sendNotificationToFirebase(String ticketId) async {
    try {
      // 1. إذا كانت تذكرة عادية (ليست مجدولة)، أرسل إشعاراً للفني المختار
      if (!_isScheduledMode && _selectedTech != null) {
        await FirebaseFirestore.instance.collection('notifications').add({
          'toUser': _selectedTech, // يذهب لاسم الفني
          'title': "تذكرة جديدة #$ticketId",
          'body': "العميل: ${_nameController.text} \nالعنوان: ${_addressController.text}",
          'createdAt': FieldValue.serverTimestamp(), // الوقت الحالي (لحل مشكلة الترتيب)
          'isRead': false,
          'ticketId': ticketId,
          'type': 'new_ticket'
        });
        print("✅ تم إرسال الإشعار للفني: $_selectedTech");
      }

      // 2. إذا كانت مجدولة، يمكنك إضافة منطق آخر (مثل تنبيه محلي)
      if (_isScheduledMode && _scheduledDate != null) {
        // يمكنك إبقاء هذا السطر إذا كان NotificationHelper يعمل للتنبيهات المحلية
        NotificationHelper.scheduleNotification(
            DateTime.now().millisecond,
            "تذكرة مجدولة ($ticketId)",
            "العميل: ${_nameController.text}",
            _scheduledDate!
        );
      }
    } catch (e) {
      print("⚠️ فشل إرسال الإشعار: $e");
    }
  }

  void _showMessage(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: isError ? Colors.red : Colors.green, behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isMobile = screenWidth < 800;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.grey[50],
      insetPadding: isMobile ? const EdgeInsets.all(10) : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: isMobile ? screenWidth : 950,
        height: isMobile ? double.infinity : 700,
        padding: const EdgeInsets.all(0),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(color: Colors.teal, borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Row(children: [Icon(Icons.add_to_photos_outlined, color: Colors.white, size: 28), SizedBox(width: 12), Text("تذكرة جديدة", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))]), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white, size: 28))]),
            ),

            Expanded(
              child: IgnorePointer(
                ignoring: _isLoading,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: isMobile ? _buildMobileLayout() : _buildDesktopLayout(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    return ListView(children: [_buildCustomerSection(), const Divider(height: 40, thickness: 1.5), _buildActionSection()]);
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: SingleChildScrollView(child: _buildCustomerSection())),
        const SizedBox(width: 40), const VerticalDivider(width: 1.5, color: Colors.grey), const SizedBox(width: 40),
        Expanded(flex: 4, child: SingleChildScrollView(child: _buildActionSection())),
      ],
    );
  }

  Widget _buildCustomerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader("بيانات العميل", Icons.person_outline), const SizedBox(height: 20),
        Row(children: [Expanded(child: _customField(_nameController, "اسم المشترك الثلاثي", Icons.account_circle)), const SizedBox(width: 12), InkWell(onTap: _isChecking ? null : _checkHistory, borderRadius: BorderRadius.circular(12), child: Container(height: 55, width: 55, decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.teal.withOpacity(0.5), width: 1.5)), child: _isChecking ? const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))) : const Icon(Icons.history, color: Colors.teal, size: 28)))]),
        if (_historyCount > 0) Container(margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.orange, width: 1.5)), child: Row(children: [const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24), const SizedBox(width: 10), Text("تنبيه: هذا المشترك لديه $_historyCount تذاكر سابقة!", style: TextStyle(color: Colors.orange[900], fontWeight: FontWeight.bold, fontSize: 15))])),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (ctx, constraints) {
          return constraints.maxWidth < 500
              ? Column(children: [_customField(_phoneController, "رقم الهاتف (07xxxxxxxxx)", Icons.phone, isNumber: true), const SizedBox(height: 20), _customField(_addressController, "العنوان / أقرب نقطة دالة (اختياري)", Icons.location_on, isRequired: false)])
              : Row(children: [Expanded(child: _customField(_phoneController, "رقم الهاتف (07xxxxxxxxx)", Icons.phone, isNumber: true)), const SizedBox(width: 20), Expanded(child: _customField(_addressController, "العنوان / أقرب نقطة دالة (اختياري)", Icons.location_on, isRequired: false))]);
        }),
        const SizedBox(height: 35),
        _sectionHeader("تفاصيل العمل", Icons.work_outline), const SizedBox(height: 20),
        DropdownButtonFormField<String>(
            value: _selectedType,
            decoration: _fieldDecor("نوع العملية المطلوبة", Icons.category),
            items: _operationTypes.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
            onChanged: (v) => setState(() {
              _selectedType = v;
              if (v != 'صيانة') _descController.clear();
            }),
            validator: (v) => v == null ? "يرجى اختيار نوع العملية" : null
        ),
        if (_selectedType == 'صيانة') ...[
          const SizedBox(height: 20),
          _customField(_descController, "وصف المشكلة / تفاصيل العطل", Icons.description, maxLines: 4),
        ],
      ],
    );
  }

  Widget _buildActionSection() {
    Color activeColor = _isScheduledMode ? Colors.purple : Colors.teal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader("التوجيه والجدولة", Icons.assignment_turned_in, color: activeColor), const SizedBox(height: 20),
        Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade300)), child: Row(children: [_buildTab("إرسال فوري للفني", !_isScheduledMode, Colors.teal, () { setState(() => _isScheduledMode = false); if(_scheduledDate != null) _clearDate(); }), _buildTab("جدولة لموعد لاحق", _isScheduledMode, Colors.purple, () => setState(() => _isScheduledMode = true))])),
        const SizedBox(height: 30),

        AnimatedCrossFade(
          duration: const Duration(milliseconds: 300),
          crossFadeState: !_isScheduledMode ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          firstChild: DropdownButtonFormField<String>(
              value: _selectedTech,
              items: _techniciansList.map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
              onChanged: (v) => setState(() => _selectedTech = v),
              decoration: _fieldDecor("اختر الفني الميداني", Icons.engineering, activeColor: Colors.teal),
              validator: (v) => !_isScheduledMode && v == null ? "يجب اختيار فني للمهمة الفورية" : null
          ),
          secondChild: Column(
            children: [
              InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                      decoration: BoxDecoration(border: Border.all(color: _scheduledDate == null ? Colors.grey.shade400 : Colors.purple, width: 2), borderRadius: BorderRadius.circular(12), color: _scheduledDate == null ? Colors.white : Colors.purple.shade50),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.calendar_month_rounded, color: _scheduledDate == null ? Colors.grey : Colors.purple, size: 32),
                        const SizedBox(width: 15),
                        Text(_scheduledDate == null ? "اضغط هنا لتحديد الموعد" : "${_scheduledDate!.day}/${_scheduledDate!.month} الساعة ${_scheduledDate!.hour > 12 ? _scheduledDate!.hour - 12 : (_scheduledDate!.hour == 0 ? 12 : _scheduledDate!.hour)}:${_scheduledDate!.minute.toString().padLeft(2,'0')} ${_scheduledDate!.hour >= 12 ? 'م' : 'ص'}", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _scheduledDate == null ? Colors.grey[700] : Colors.purple[800])),
                        if(_scheduledDate != null) ...[const SizedBox(width: 10), IconButton(onPressed: _clearDate, icon: const Icon(Icons.cancel, color: Colors.purple), tooltip: "إلغاء الموعد")]
                      ]))
              ),
              if (_isScheduledMode && _scheduledDate == null)
                Padding(padding: const EdgeInsets.only(top: 8.0), child: Text("يجب تحديد موعد للجدولة *", style: TextStyle(color: Colors.red[700], fontSize: 13))),
            ],
          ),
        ),

        const SizedBox(height: 25),
        _customField(_notesController, "ملاحظات إضافية (للفني)", Icons.note_alt_outlined, maxLines: 3, activeColor: activeColor, isRequired: false),
        const SizedBox(height: 30),
        SizedBox(width: double.infinity, height: 60, child: ElevatedButton.icon(onPressed: _isLoading ? null : _submit, style: ElevatedButton.styleFrom(backgroundColor: activeColor, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 4, disabledBackgroundColor: activeColor.withOpacity(0.6)), icon: _isLoading ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)) : Icon(_isScheduledMode ? Icons.alarm_add_rounded : Icons.send_rounded, size: 26), label: Text(_isLoading ? "جاري الحفظ والمعالجة..." : (_isScheduledMode ? "جدولة التذكرة وحفظها" : "إرسال فوري للفني"), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)))),
      ],
    );
  }

  Widget _sectionHeader(String title, IconData icon, {Color color = Colors.teal}) => Row(children: [Icon(icon, color: color, size: 26), const SizedBox(width: 10), Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey[800]))]);
  Widget _buildTab(String title, bool isActive, Color activeColor, VoidCallback onTap) => Expanded(child: GestureDetector(onTap: onTap, child: AnimatedContainer(duration: const Duration(milliseconds: 200), padding: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: isActive ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 6, spreadRadius: 1)] : []), child: Text(title, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: isActive ? activeColor : Colors.grey[600])))));

  Widget _customField(TextEditingController controller, String label, IconData icon, {bool isNumber = false, int maxLines = 1, Color activeColor = Colors.teal, bool isRequired = true}) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.phone : TextInputType.text,
      maxLines: maxLines,
      validator: (val) {
        if (!isRequired) return null;
        if (label.contains("ملاحظات")) return null;
        if (val == null || val.isEmpty) return "هذا الحقل مطلوب";
        if (isNumber) {
          if (!RegExp(r'^[0-9]+$').hasMatch(val)) return "يجب إدخال أرقام فقط";
          if (val.length < 10) return "رقم الهاتف قصير جداً";
        }
        return null;
      },
      decoration: _fieldDecor(label, icon, activeColor: activeColor),
    );
  }

  InputDecoration _fieldDecor(String label, IconData icon, {Color activeColor = Colors.teal}) => InputDecoration(labelText: label, labelStyle: TextStyle(color: Colors.grey[700]), prefixIcon: Icon(icon, color: Colors.grey[500], size: 22), filled: true, fillColor: Colors.grey[50], contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300, width: 1.5)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: activeColor, width: 2.5)), errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.red, width: 1.5)));
}