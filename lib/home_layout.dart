import 'package:flutter/material.dart';
import 'main.dart';
import 'dashboard_screen.dart'; // ✅ تمت إضافة هذا السطر الهام
import 'ticket_list_screen.dart';
import 'material_screen.dart';
import 'profile_screen.dart';
import 'services/notification_helper.dart';

class MainLayoutScreen extends StatefulWidget {
  const MainLayoutScreen({super.key});

  @override
  State<MainLayoutScreen> createState() => _MainLayoutScreenState();
}

class _MainLayoutScreenState extends State<MainLayoutScreen> {
  int _currentIndex = 0;

  void _goToTicketTab(int tabIndex) {
    setState(() {
      globalTicketTabIndex = tabIndex;
      _currentIndex = 1;
    });
  }

  @override
  void initState() {
    super.initState();
    NotificationHelper.init();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      DashboardScreen(onNavigateToTickets: _goToTicketTab), // 0
      const TicketListScreen(), // 1
      const MaterialScreen(), // 2
      const ProfileScreen(), // 3
    ];

    return Scaffold(
      body: screens[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'لوحة التحكم'),
          NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number), label: 'التذاكر'),
          NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), selectedIcon: Icon(Icons.shopping_bag), label: 'المواد'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }
}