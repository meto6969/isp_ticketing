import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'ticket_detail_screen.dart';
import 'add_ticket_dialog.dart';
import 'user_manager.dart';
import 'notifications_screen.dart';
import 'services/notification_service.dart';
import 'ticket_search_delegate.dart';

// ✅✅ الحل: تعريف المتغير هنا ليصبح عاماً (Global) ✅✅
int globalTicketTabIndex = 0;

class TicketListScreen extends StatefulWidget {
  const TicketListScreen({super.key});

  @override
  State<TicketListScreen> createState() => _TicketListScreenState();
}

class _TicketListScreenState extends State<TicketListScreen> {
  int _selectedFilterIndex = 0;
  bool _isLoadingUser = true;

  final List<Map<String, dynamic>> _filters = [
    {'title': 'الكل', 'status': null, 'icon': Icons.dashboard},
    {'title': 'مفتوحة', 'status': 'Open', 'icon': Icons.lock_open},
    {'title': 'قيد العمل', 'status': 'In Progress', 'icon': Icons.handyman},
    {'title': 'مكتملة', 'status': 'Done', 'icon': Icons.check_circle},
    {'title': 'ملغاة', 'status': 'Canceled', 'icon': Icons.cancel},
    {'title': 'مؤجلة', 'status': 'Postponed', 'icon': Icons.watch_later},
    {'title': 'مجدولة', 'status': 'SCHEDULED_TAB', 'icon': Icons.event},
  ];

  @override
  void initState() {
    super.initState();
    // استعادة آخر فلتر تم اختياره
    _selectedFilterIndex = globalTicketTabIndex;
    _forceLoadUserData();
  }

  // --- دوال تحميل المستخدم (كما هي) ---
  Future<void> _forceLoadUserData() async {
    if (UserManager.myNameArabic.isNotEmpty && UserManager.myNameArabic != "...") {
      if (mounted) setState(() => _isLoadingUser = false);
      return;
    }
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      if (mounted) setState(() => _isLoadingUser = true);
      try {
        await _fetchUserFromFirestore(currentUser).timeout(const Duration(seconds: 3), onTimeout: () {
          _activateEmergencyMode(currentUser);
        });
      } catch (e) {
        _activateEmergencyMode(currentUser);
      } finally {
        if (mounted) setState(() => _isLoadingUser = false);
      }
    } else {
      if (mounted) setState(() => _isLoadingUser = false);
    }
  }

  Future<void> _fetchUserFromFirestore(User currentUser) async {
    var userDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get();
    Map<String, dynamic>? data;
    if (userDoc.exists) {
      data = userDoc.data();
    } else {
      var query = await FirebaseFirestore.instance.collection('users').where('email', isEqualTo: currentUser.email).get();
      if (query.docs.isNotEmpty) data = query.docs.first.data();
    }
    if (mounted) {
      setState(() {
        if (data != null) {
          UserManager.myNameArabic = data['name'] ?? data['nameArabic'] ?? '';
          UserManager.isAdmin = data['role'] == 'admin';
          UserManager.myId = userDoc.exists ? userDoc.id : currentUser.uid;
        } else {
          _activateEmergencyMode(currentUser);
        }
      });
    }
  }

  void _activateEmergencyMode(User currentUser) {
    if (!mounted) return;
    setState(() {
      String fallbackName = currentUser.displayName ?? currentUser.email?.split('@')[0] ?? "فني";
      if (UserManager.myNameArabic.isEmpty) {
        UserManager.myNameArabic = fallbackName;
      }
      UserManager.isAdmin = false;
      UserManager.myId = currentUser.uid;
    });
  }
  // ---------------------------------------------------

  void _onFilterSelected(int index) {
    setState(() {
      _selectedFilterIndex = index;
      // ✅ تحديث المتغير العام عند الضغط
      globalTicketTabIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    String? filterStatus = _filters[_selectedFilterIndex]['status'];
    bool isScheduledTab = filterStatus == 'SCHEDULED_TAB';

    String displayName = UserManager.myNameArabic.isNotEmpty
        ? UserManager.myNameArabic
        : (FirebaseAuth.instance.currentUser?.email?.split('@')[0] ?? "فني");

    Query query;
    if (isScheduledTab) {
      query = FirebaseFirestore.instance.collection('scheduled_tickets').orderBy('scheduledDate', descending: false);
    } else {
      query = FirebaseFirestore.instance.collection('tickets').orderBy('dateCreated', descending: true);
      if (filterStatus != null) {
        query = query.where('status', isEqualTo: filterStatus);
      }
      if (!UserManager.isAdmin && UserManager.myNameArabic.isNotEmpty) {
        query = query.where('technician', isEqualTo: UserManager.myNameArabic);
      }
    }

    final backgroundColor = const Color(0xFFF5F7FA);
    final primaryColor = Colors.teal;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("سجل التذاكر", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
            if (!UserManager.isAdmin)
              Text("مرحباً، $displayName", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ],
        ),
        iconTheme: const IconThemeData(color: Colors.black87),
        actions: [
          IconButton(
            onPressed: () => showSearch(context: context, delegate: TicketSearchDelegate()),
            icon: const Icon(Icons.search, color: Colors.teal),
            tooltip: "بحث",
          ),
          _buildNotificationIcon(),
          const SizedBox(width: 10),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey[200], height: 1.0),
        ),
      ),
      floatingActionButton: UserManager.isAdmin
          ? FloatingActionButton.extended(
        onPressed: () => showDialog(context: context, builder: (context) => const AddTicketDialog()),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.add_task),
        label: const Text("تذكرة جديدة", style: TextStyle(fontWeight: FontWeight.bold)),
      )
          : null,
      body: Column(
        children: [
          // شريط الفلاتر
          Container(
            height: 70,
            padding: const EdgeInsets.symmetric(vertical: 12),
            color: backgroundColor,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filters.length,
              separatorBuilder: (ctx, i) => const SizedBox(width: 10),
              itemBuilder: (ctx, index) {
                final isSelected = _selectedFilterIndex == index;
                return FilterChip(
                  label: Text(_filters[index]['title']),
                  avatar: Icon(_filters[index]['icon'] as IconData, size: 18, color: isSelected ? Colors.white : Colors.teal),
                  selected: isSelected,
                  onSelected: (val) => _onFilterSelected(index),
                  selectedColor: primaryColor,
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? Colors.transparent : Colors.grey.shade300)),
                  elevation: isSelected ? 2 : 0,
                  pressElevation: 2,
                );
              },
            ),
          ),

          // القائمة
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: query.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return _buildErrorState(snapshot.error.toString());
                if (snapshot.connectionState == ConnectionState.waiting) return _buildLoadingState();

                var docs = snapshot.data!.docs;
                if (!UserManager.isAdmin && UserManager.myNameArabic.isNotEmpty) {
                  docs = docs.where((d) { try { return (d.data() as Map<String, dynamic>)['technician'] == UserManager.myNameArabic; } catch (e) { return true; } }).toList();
                }

                if (docs.isEmpty) return _buildEmptyState(isScheduledTab);

                return LayoutBuilder(
                  builder: (context, constraints) {
                    bool isDesktop = constraints.maxWidth > 900;
                    bool isTablet = constraints.maxWidth > 600 && constraints.maxWidth <= 900;
                    int crossAxisCount = isDesktop ? 4 : (isTablet ? 2 : 1);

                    if (crossAxisCount > 1) {
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          childAspectRatio: 1.5,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                        ),
                        itemCount: docs.length,
                        itemBuilder: (context, index) => _buildModernTicketCard(docs[index], isScheduledTab),
                      );
                    } else {
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: docs.length,
                        itemBuilder: (context, index) => _buildModernTicketCard(docs[index], isScheduledTab),
                      );
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- تصميم البطاقة ---
  Widget _buildModernTicketCard(DocumentSnapshot ticket, bool isScheduled) {
    var data = ticket.data() as Map<String, dynamic>;
    String ticketId = ticket.id;
    String shortId = "#${ticketId.substring(0, 5)}";

    String customerName = data['customerName'] ?? "بدون اسم";
    String address = data['address'] ?? "العنوان غير محدد";
    String status = data['status'] ?? "Open";
    String type = data['operationType'] ?? data['type'] ?? "خدمة";

    String dateLabel = isScheduled ? _formatDateSafe(data['scheduledDate']) : _formatDateSafe(data['dateCreated']);

    Color statusColor; Color statusBg;
    switch (status) {
      case 'Open': statusColor = Colors.orange[800]!; statusBg = Colors.orange[50]!; break;
      case 'In Progress': statusColor = Colors.purple[800]!; statusBg = Colors.purple[50]!; break;
      case 'Done': statusColor = Colors.green[800]!; statusBg = Colors.green[50]!; break;
      case 'Canceled': statusColor = Colors.red[800]!; statusBg = Colors.red[50]!; break;
      case 'Postponed': statusColor = Colors.amber[900]!; statusBg = Colors.amber[50]!; break;
      default: statusColor = Colors.blue[800]!; statusBg = Colors.blue[50]!;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isScheduled ? const Color(0xFFF0FDF4) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: isScheduled ? Colors.teal.withOpacity(0.3) : Colors.grey.shade100),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TicketDetailScreen(ticket: ticket))),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: ticketId));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text("تم نسخ المعرف ✅"), backgroundColor: Colors.teal.shade800, behavior: SnackBarBehavior.floating, duration: const Duration(milliseconds: 800)));
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          children: [
                            Text(shortId, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'monospace', color: Colors.blueGrey[700])),
                            const SizedBox(width: 4),
                            Icon(Icons.copy_all, size: 14, color: Colors.blueGrey[400]),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
                      child: Text(_translateStatus(status), style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11)),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.teal[50],
                      radius: 20,
                      child: Icon(_getIconForType(type), color: Colors.teal),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(customerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                          Text(type, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),

                const Divider(height: 20, thickness: 0.5),

                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 16, color: Colors.blue[400]),
                    const SizedBox(width: 4),
                    Expanded(child: Text(address, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[700], fontSize: 12))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(isScheduled ? Icons.event_available : Icons.access_time, size: 16, color: isScheduled ? Colors.teal : Colors.purple[300]),
                    const SizedBox(width: 4),
                    Text(dateLabel, style: TextStyle(fontSize: 12, color: Colors.grey[700], fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- دوال مساعدة ---
  Widget _buildNotificationIcon() {
    return StreamBuilder<QuerySnapshot>(
      stream: NotificationService().getUnreadCount(),
      builder: (context, snapshot) {
        int unreadCount = snapshot.hasData ? snapshot.data!.docs.length : 0;
        return Stack(
          alignment: Alignment.center,
          children: [
            IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())), icon: const Icon(Icons.notifications_none, color: Colors.black87)),
            if (unreadCount > 0)
              Positioned(right: 8, top: 8, child: Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), constraints: const BoxConstraints(minWidth: 16, minHeight: 16), child: Text('$unreadCount', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center)))
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(bool isScheduled) {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(isScheduled ? Icons.event_busy : Icons.inbox, size: 80, color: Colors.grey[300]),
      const SizedBox(height: 15),
      Text("لا توجد تذاكر هنا", style: TextStyle(color: Colors.grey[500], fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 5),
      Text("جرب تغيير الفلتر أو إضافة تذكرة جديدة", style: TextStyle(color: Colors.grey[400], fontSize: 14)),
    ]));
  }

  Widget _buildLoadingState() => const Center(child: CircularProgressIndicator());
  Widget _buildErrorState(String error) => Center(child: Text("حدث خطأ: $error", style: const TextStyle(color: Colors.red)));

  String _formatDateSafe(dynamic dateData) {
    if (dateData == null) return "";
    try {
      DateTime d;
      if (dateData is Timestamp) { d = dateData.toDate(); }
      else if (dateData is String) { d = DateTime.parse(dateData); }
      else { return ""; }
      String period = d.hour >= 12 ? "م" : "ص";
      int hour = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
      String minute = d.minute.toString().padLeft(2, '0');
      return "${d.year}-${d.month}-${d.day} ($hour:$minute $period)";
    } catch (e) { return ""; }
  }

  String _translateStatus(String s) {
    switch(s) { case 'Open': return 'مفتوحة'; case 'In Progress': return 'قيد العمل'; case 'Done': return 'مكتملة'; case 'Canceled': return 'ملغاة'; case 'Postponed': return 'مؤجلة'; default: return s; }
  }

  IconData _getIconForType(String type) {
    if (type.contains('صيانة')) return Icons.build_circle_outlined;
    if (type.contains('تنصيب')) return Icons.settings_input_antenna;
    if (type.contains('تجديد')) return Icons.autorenew;
    return Icons.confirmation_number_outlined;
  }
}