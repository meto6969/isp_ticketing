import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart' as intl;

import 'services/firebase_helper.dart';
import 'services/stock_manager.dart';
import 'services/pdf_service.dart';
import 'user_manager.dart';

class TicketDetailScreen extends StatefulWidget {
  final DocumentSnapshot ticket;

  const TicketDetailScreen({super.key, required this.ticket});

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  bool _isLoading = false;
  String _loadingText = "جاري المعالجة...";
  final _formKey = GlobalKey<FormState>();
  late String _currentStatus;
  late Map<String, dynamic> data;

  // المتحكمات
  final _cabinCtrl = TextEditingController();
  final _extraCostCtrl = TextEditingController(text: '0');
  final _subPriceCtrl = TextEditingController();
  final _monthsCtrl = TextEditingController();
  final _closingNotesCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  final _usedCableCtrl = TextEditingController(text: '0');
  final _cablePriceCtrl = TextEditingController(text: '0');

  final _usedOnuCtrl = TextEditingController(text: '0');
  final _onuPriceCtrl = TextEditingController(text: '0');

  final _usedRouterCtrl = TextEditingController(text: '0');
  final _routerPriceCtrl = TextEditingController(text: '0');

  List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    data = widget.ticket.data() as Map<String, dynamic>;
    _currentStatus = data['status'] ?? 'Open';
    _loadTicketDataIfClosed();
  }

  void _loadTicketDataIfClosed() {
    if (_currentStatus == 'Done') {
      _cabinCtrl.text = data['cabin_number']?.toString() ?? '';
      _subPriceCtrl.text = data['subscriptionCost']?.toString() ?? '0';
      _monthsCtrl.text = data['months_count']?.toString() ?? '0';
      _closingNotesCtrl.text = data['closing_notes'] ?? '';

      _usedCableCtrl.text = data['used_cable']?.toString() ?? '0';
      _cablePriceCtrl.text = data['cable_price']?.toString() ?? '0';

      _usedOnuCtrl.text = data['used_onu']?.toString() ?? '0';
      _onuPriceCtrl.text = data['onu_price']?.toString() ?? '0';

      _usedRouterCtrl.text = data['used_router']?.toString() ?? '0';
      _routerPriceCtrl.text = data['router_price']?.toString() ?? '0';

      _extraCostCtrl.text = data['extra_cost']?.toString() ?? '0';
    }
  }

  @override
  void dispose() {
    _cabinCtrl.dispose(); _subPriceCtrl.dispose(); _monthsCtrl.dispose();
    _closingNotesCtrl.dispose(); _reasonCtrl.dispose();
    _usedCableCtrl.dispose(); _usedOnuCtrl.dispose(); _usedRouterCtrl.dispose();
    _cablePriceCtrl.dispose(); _onuPriceCtrl.dispose(); _routerPriceCtrl.dispose();
    _extraCostCtrl.dispose();
    super.dispose();
  }

  // ========================== المنطق البرمجي ==========================

  bool get _isRenewTicket {
    String type = data['operationType'] ?? data['type'] ?? '';
    return type.contains('تجديد');
  }

  Future<Position?> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition();
    } catch (e) { return null; }
  }

  Future<void> _makePhoneCall() async {
    final Uri launchUri = Uri(scheme: 'tel', path: data['phone'] ?? '');
    if (await canLaunchUrl(launchUri)) await launchUrl(launchUri);
  }

  Future<void> _openWhatsApp() async {
    String phoneNumber = data['phone'] ?? '';
    if (phoneNumber.isEmpty) return;
    String cleanNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (cleanNumber.startsWith('07')) cleanNumber = '964${cleanNumber.substring(1)}';
    final Uri whatsappUrl = Uri.parse("https://wa.me/$cleanNumber");
    if (await canLaunchUrl(whatsappUrl)) await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
  }

  Future<void> _openMap() async {
    if(data['latitude'] == null || data['longitude'] == null) return;
    final Uri googleMapsUrl = Uri.parse("http://googleusercontent.com/maps.google.com/maps?q=${data['latitude']},${data['longitude']}");
    if (await canLaunchUrl(googleMapsUrl)) {
      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _pickImage() async {
    int maxImages = _isRenewTicket ? 1 : 5;
    if (_selectedImages.length >= maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("الحد الأقصى للصور هو $maxImages")));
      return;
    }
    final XFile? image = await _picker.pickImage(source: ImageSource.camera, imageQuality: 40);
    if (image != null) setState(() => _selectedImages.add(image));
  }

  void _removeImage(int index) => setState(() => _selectedImages.removeAt(index));

  Future<void> _startTicket() async {
    setState(() => _isLoading = true);
    await widget.ticket.reference.update({'status': 'In Progress', 'startTime': DateTime.now().toString()});
    setState(() { _currentStatus = 'In Progress'; data['status'] = 'In Progress'; _isLoading = false; });
  }

  void _showCancelDialog() {
    _reasonCtrl.clear();
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("إلغاء التذكرة"),
      content: TextField(controller: _reasonCtrl, decoration: const InputDecoration(labelText: "السبب", border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("تراجع")),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), onPressed: () {
          if(_reasonCtrl.text.isEmpty) return;
          Navigator.pop(ctx); _performCancel(_reasonCtrl.text);
        }, child: const Text("تأكيد")),
      ],
    ));
  }

  void _showPostponeDialog() async {
    _reasonCtrl.clear();
    DateTime? pickedDate = await showDatePicker(
      context: context, initialDate: DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now(), lastDate: DateTime(2030),
      builder: (context, child) => Theme(data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Colors.orange)), child: child!),
    );
    if (pickedDate == null || !mounted) return;

    TimeOfDay? pickedTime = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    if (pickedTime == null || !mounted) return;

    DateTime finalDate = DateTime(pickedDate.year, pickedDate.month, pickedDate.day, pickedTime.hour, pickedTime.minute);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("تأجيل التذكرة"),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text("الموعد الجديد: ${intl.DateFormat('yyyy-MM-dd HH:mm').format(finalDate)}"),
          const SizedBox(height: 10),
          TextField(controller: _reasonCtrl, decoration: const InputDecoration(labelText: "السبب (مطلوب)", border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("تراجع")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            onPressed: () {
              if(_reasonCtrl.text.isEmpty) return;
              Navigator.pop(ctx); _performPostpone(finalDate, _reasonCtrl.text);
            },
            child: const Text("تأكيد التأجيل"),
          ),
        ],
      ),
    );
  }

  Future<void> _performPostpone(DateTime date, String reason) async {
    setState(() => _isLoading = true);
    var newData = widget.ticket.data() as Map<String, dynamic>;
    newData['scheduledDate'] = date.toString();
    newData['postponeReason'] = reason;
    newData['postponedBy'] = UserManager.myNameArabic;
    newData['status'] = 'Open';

    WriteBatch batch = FirebaseFirestore.instance.batch();
    DocumentReference newRef = FirebaseFirestore.instance.collection('scheduled_tickets').doc(widget.ticket.id);
    DocumentReference oldRef = widget.ticket.reference;

    if (oldRef.path == newRef.path) {
      await newRef.update(newData);
    } else {
      batch.set(newRef, newData);
      batch.delete(oldRef);
      await batch.commit();
    }
    setState(() => _isLoading = false);
    if(mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("⏰ تم التأجيل"), backgroundColor: Colors.orange));
      Navigator.pop(context);
    }
  }

  Future<void> _performCancel(String reason) async {
    setState(() => _isLoading = true);
    await widget.ticket.reference.update({'status': 'Canceled', 'cancelReason': reason, 'closedAt': DateTime.now().toIso8601String(), 'closed_by': UserManager.myNameArabic});
    setState(() { _currentStatus = 'Canceled'; data['status'] = 'Canceled'; _isLoading = false; });
  }

  // ✅✅ الإغلاق النهائي ✅✅
  Future<void> _completeTicket() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("⚠️ يرجى تعبئة جميع الحقول المطلوبة"), backgroundColor: Colors.red));
      return;
    }

    int requiredImages = _isRenewTicket ? 1 : 5;
    if (_selectedImages.length < requiredImages) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("⚠️ يجب إرفاق $requiredImages صور توثيق"), backgroundColor: Colors.red));
      return;
    }

    setState(() { _isLoading = true; _loadingText = "جاري المعالجة..."; });

    try {
      int uCable = int.tryParse(_usedCableCtrl.text) ?? 0;
      int uOnu = int.tryParse(_usedOnuCtrl.text) ?? 0;
      int uRouter = int.tryParse(_usedRouterCtrl.text) ?? 0;

      if (!_isRenewTicket) {
        if (uCable > 0 || uOnu > 0 || uRouter > 0) {
          bool hasStock = await StockManager().deductStock(UserManager.myId, uCable, uOnu, uRouter);
          if (!hasStock) {
            setState(() => _isLoading = false);
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text("❌ رصيدك غير كافٍ"),
                content: const Text("لا تمتلك مواد كافية في مخزنك الشخصي لإتمام هذه العملية."),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("حسناً"))],
              ),
            );
            return;
          }
        }
      }

      setState(() => _loadingText = "جاري حفظ البيانات...");
      Position? currentPos = await _getCurrentLocation();

      double cablePrice = double.tryParse(_cablePriceCtrl.text) ?? 0;
      double onuPrice = double.tryParse(_onuPriceCtrl.text) ?? 0;
      double routerPrice = double.tryParse(_routerPriceCtrl.text) ?? 0;
      double subPrice = double.tryParse(_subPriceCtrl.text) ?? 0;
      double extraCost = double.tryParse(_extraCostCtrl.text) ?? 0;

      Map<String, dynamic> closingData = {
        'status': 'Done',
        'closedAt': DateTime.now().toIso8601String(),
        'closed_by': UserManager.myNameArabic,
        'subscriptionCost': subPrice,
        'months_count': int.tryParse(_monthsCtrl.text) ?? 0,
        'closing_notes': _closingNotesCtrl.text,
        'closing_images': [],
      };

      if (!_isRenewTicket) {
        closingData.addAll({
          'cabin_number': _cabinCtrl.text,
          'used_cable': uCable,
          'used_onu': uOnu,
          'used_router': uRouter,
          'cable_price': cablePrice,
          'onu_price': onuPrice,
          'router_price': routerPrice,
          'extra_cost': extraCost,
          'total_material_cost': cablePrice + onuPrice + routerPrice + extraCost,
        });
      }

      if (currentPos != null) {
        closingData['latitude'] = currentPos.latitude;
        closingData['longitude'] = currentPos.longitude;
      }

      await widget.ticket.reference.update(closingData);

      setState(() { _currentStatus = 'Done'; data['status'] = 'Done'; });
      if(mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم الإغلاق بنجاح"), backgroundColor: Colors.green));
      }

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
    } finally {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  // ========================== واجهة المستخدم (UI) ==========================

  @override
  Widget build(BuildContext context) {
    String dateStr = "";
    if (data['dateCreated'] != null) {
      try {
        DateTime d = (data['dateCreated'] is Timestamp) ? (data['dateCreated'] as Timestamp).toDate() : DateTime.parse(data['dateCreated']);
        dateStr = intl.DateFormat('yyyy-MM-dd   hh:mm a', 'ar').format(d);
      } catch (_) {}
    }

    bool canEdit = (_currentStatus == 'Open' || _currentStatus == 'In Progress');

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text("تذكرة #${widget.ticket.id.substring(0, 5)}"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildInfoCard(dateStr),
                const SizedBox(height: 20),

                // أزرار التحكم والاتصال
                if (canEdit) ...[
                  Row(
                    children: [
                      Expanded(child: _buildQuickActionBtn("اتصال", Icons.call, Colors.blue, _makePhoneCall)),
                      const SizedBox(width: 10),
                      Expanded(child: _buildQuickActionBtn("واتساب", Icons.chat, Colors.green, _openWhatsApp)),
                      if(data['latitude'] != null) ...[
                        const SizedBox(width: 10),
                        Expanded(child: _buildQuickActionBtn("الموقع", Icons.map, Colors.orange[800]!, _openMap)),
                      ]
                    ],
                  ),
                  const SizedBox(height: 20),
                ],

                if (_currentStatus == 'Open')
                  SizedBox(
                    height: 55,
                    child: ElevatedButton.icon(onPressed: _startTicket, icon: const Icon(Icons.play_arrow), label: const Text("استلام وبدء العمل", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
                  ),

                if (_currentStatus == 'Open' || _currentStatus == 'In Progress') ...[
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(child: OutlinedButton.icon(onPressed: _showPostponeDialog, icon: const Icon(Icons.watch_later, color: Colors.amber), label: const Text("تأجيل", style: TextStyle(color: Colors.amber)), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.amber), padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                      const SizedBox(width: 10),
                      Expanded(child: OutlinedButton.icon(onPressed: _showCancelDialog, icon: const Icon(Icons.cancel, color: Colors.red), label: const Text("إلغاء", style: TextStyle(color: Colors.red)), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red), padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                    ],
                  ),
                  const SizedBox(height: 25),
                ],

                if (_currentStatus != 'Canceled') _buildClosingForm(),

                if (_currentStatus == 'Done')
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: OutlinedButton.icon(
                        onPressed: () {
                          Map<String, dynamic> printData = Map.from(data);
                          printData['subscriptionCost'] = double.tryParse(_subPriceCtrl.text) ?? 0;
                          PdfService().printTicket(printData, widget.ticket.id);
                        },
                        icon: const Icon(Icons.print),
                        label: const Text("طباعة الفاتورة"),
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15))
                    ),
                  )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(String dateStr) {
    Color statusColor = _getStatusColor(_currentStatus);
    return _buildCard(
      title: "بيانات التذكرة",
      icon: Icons.info_outline,
      child: Column(
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text("الحالة:", style: TextStyle(color: Colors.grey)),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: Text(_translateStatus(_currentStatus), style: TextStyle(color: statusColor, fontWeight: FontWeight.bold)))
          ]),
          const Divider(),
          _row("العميل", data['customerName'], Icons.person),
          _row("الهاتف", data['phone'], Icons.phone),
          _row("العنوان", data['address'], Icons.location_on),
          _row("النوع", data['operationType'] ?? data['type'], Icons.category),
          if ((data['notes'] ?? '').isNotEmpty) ...[
            const Divider(),
            _row("ملاحظات", data['notes'], Icons.note, isAlert: true),
          ]
        ],
      ),
    );
  }

  Widget _buildClosingForm() {
    bool isDone = _currentStatus == 'Done';
    bool enabled = !isDone;

    if(_currentStatus == 'Open') return const SizedBox();

    return Form(
      key: _formKey,
      child: Column(
        children: [
          _sectionHeader("بيانات الإغلاق"),

          // ✅ إذا لم يكن تجديد -> اعرض الكابينة والمواد
          if (!_isRenewTicket) ...[
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)]),
              child: _buildTextField(_cabinCtrl, "رقم الكابينة / الزون", isRequired: true, enabled: enabled),
            ),
            const SizedBox(height: 20),

            _sectionHeader("📦 المواد المستهلكة والأسعار"),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.blue.shade100)),
              child: Column(
                children: [
                  _buildMaterialRow("ONU", _usedOnuCtrl, _onuPriceCtrl, enabled),
                  const Divider(),
                  _buildMaterialRow("راوتر", _usedRouterCtrl, _routerPriceCtrl, enabled),
                  const Divider(),
                  _buildMaterialRow("كيبل (متر)", _usedCableCtrl, _cablePriceCtrl, enabled),
                  const Divider(),
                  Row(
                    children: [
                      const Expanded(flex: 2, child: Text("مواد أخرى (كلفة):", style: TextStyle(fontWeight: FontWeight.bold))),
                      const SizedBox(width: 10),
                      Expanded(flex: 3, child: _buildTextField(_extraCostCtrl, "السعر (د.ع)", isNumber: true, isRequired: true, enabled: enabled)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ✅ الاشتراك (يظهر للجميع)
          _sectionHeader("💰 تفاصيل الاشتراك"),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Expanded(child: _buildTextField(_monthsCtrl, "عدد الأشهر", isNumber: true, isRequired: true, enabled: enabled)),
                const SizedBox(width: 15),
                Expanded(child: _buildTextField(_subPriceCtrl, "سعر الاشتراك الكلي", isNumber: true, isRequired: true, enabled: enabled)),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // الملاحظات
          _sectionHeader("📝 ملاحظات الإغلاق"),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: _buildTextField(_closingNotesCtrl, "ملاحظات إضافية (اختياري)", maxLines: 3, isRequired: false, enabled: enabled),
          ),
          const SizedBox(height: 20),

          // ✅ الصور
          if (!isDone) ...[
            _sectionHeader("📷 صور التوثيق (${_isRenewTicket ? '1' : '5'} مطلوبة)"),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  SizedBox(
                    height: 100,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        if (_selectedImages.length < (_isRenewTicket ? 1 : 5))
                          InkWell(
                            onTap: _pickImage,
                            child: Container(width: 80, margin: const EdgeInsets.only(left: 10), decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey)), child: const Icon(Icons.camera_alt, color: Colors.grey, size: 30)),
                          ),
                        ..._selectedImages.asMap().entries.map((e) => Stack(children: [
                          Container(width: 80, margin: const EdgeInsets.only(left: 10), decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), image: DecorationImage(image: FileImage(File(e.value.path)), fit: BoxFit.cover))),
                          Positioned(top: 0, right: 0, child: InkWell(onTap: () => _removeImage(e.key), child: const CircleAvatar(radius: 10, backgroundColor: Colors.red, child: Icon(Icons.close, size: 12, color: Colors.white))))
                        ])),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text("${_selectedImages.length} / ${_isRenewTicket ? 1 : 5} صور", style: TextStyle(color: _selectedImages.length == (_isRenewTicket ? 1 : 5) ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _completeTicket,
                icon: _isLoading ? const SizedBox() : const Icon(Icons.check_circle, size: 28),
                label: _isLoading
                    ? Text(_loadingText, style: const TextStyle(fontSize: 16))
                    : const Text("إتمام التذكرة وإغلاقها ✅", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              ),
            ),

            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _showCancelDialog,
              icon: const Icon(Icons.cancel, color: Colors.red),
              label: const Text("إلغاء التذكرة", style: TextStyle(color: Colors.red)),
            )
          ]
        ],
      ),
    );
  }

  // --- Helpers ---
  // ✅✅ هذه الدالة التي كانت ناقصة ✅✅
  Widget _buildCard({required String title, required IconData icon, required Widget child}) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.all(15), child: Row(children: [Icon(icon, color: Colors.teal, size: 20), const SizedBox(width: 10), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))])),
        const Divider(height: 1),
        Padding(padding: const EdgeInsets.all(20), child: child),
      ]),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 5),
      child: Row(children: [
        const Icon(Icons.label_important, size: 16, color: Colors.teal),
        const SizedBox(width: 5),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.teal)),
      ]),
    );
  }

  Widget _buildMaterialRow(String label, TextEditingController qtyCtrl, TextEditingController priceCtrl, bool enabled) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: TextFormField(
            controller: qtyCtrl,
            enabled: enabled,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              labelText: "$label (العدد)",
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              border: const OutlineInputBorder(),
              filled: !enabled,
            ),
            validator: (val) => (val == null || val.isEmpty) ? "مطلوب" : null,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: TextFormField(
            controller: priceCtrl,
            enabled: enabled,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: "سعر $label",
              suffixText: "د.ع",
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              border: const OutlineInputBorder(),
              filled: !enabled,
            ),
            validator: (val) => (val == null || val.isEmpty) ? "مطلوب" : null,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String label, {bool isNumber = false, int maxLines = 1, bool isRequired = false, bool enabled = true}) {
    return TextFormField(
      controller: ctrl,
      enabled: enabled,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: isRequired ? "$label *" : label,
        border: const OutlineInputBorder(),
        filled: !enabled,
        fillColor: Colors.grey[100],
      ),
      validator: (val) {
        if (!isRequired) return null;
        if (val == null || val.trim().isEmpty) return "هذا الحقل مطلوب";
        return null;
      },
    );
  }

  Widget _buildQuickActionBtn(String label, IconData icon, Color color, VoidCallback onTap) {
    return ElevatedButton.icon(onPressed: onTap, icon: Icon(icon, color: Colors.white, size: 18), label: Text(label, style: const TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(vertical: 12)));
  }

  Widget _row(String label, String? val, IconData icon, {bool isAlert = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [Icon(icon, size: 18, color: isAlert ? Colors.red : Colors.grey), const SizedBox(width: 10), SizedBox(width: 70, child: Text("$label:", style: TextStyle(color: Colors.grey[600]))), Expanded(child: Text(val ?? "---", style: TextStyle(fontWeight: FontWeight.bold, color: isAlert ? Colors.red : Colors.black87)))]));

  String _translateStatus(String s) { switch(s) { case 'Open': return 'مفتوحة'; case 'In Progress': return 'قيد العمل'; case 'Done': return 'مكتملة'; case 'Canceled': return 'ملغاة'; case 'Postponed': return 'مؤجلة'; default: return s; } }
  Color _getStatusColor(String s) { switch(s) { case 'Open': return Colors.orange; case 'In Progress': return Colors.purple; case 'Done': return Colors.green; case 'Canceled': return Colors.red; default: return Colors.blue; } }
}