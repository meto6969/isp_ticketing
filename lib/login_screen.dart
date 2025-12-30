import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart'; // ✅ ضروري للحفظ
import 'package:flutter/services.dart'; // ✅ لدعم Autofill
import 'services/firebase_helper.dart';
import 'services/notification_helper.dart';
import 'user_manager.dart';
import 'home_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // --- المتحكمات ---
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // --- المتغيرات ---
  bool _isLoading = false;
  bool _isObscure = true;
  bool _rememberMe = false; // ✅ متغير جديد لمربع الاختيار
  final String _domain = "@flynet.com";

  @override
  void initState() {
    super.initState();
    _requestNotificationPermission();
    _loadSavedCredentials(); // ✅ استدعاء دالة تحميل البيانات المحفوظة
  }

  // ✅ دالة تحميل البيانات عند فتح الصفحة
  void _loadSavedCredentials() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? savedUser = prefs.getString('saved_username');
    String? savedPass = prefs.getString('saved_password');
    bool? remember = prefs.getBool('remember_me');

    if (savedUser != null && savedPass != null && (remember ?? false)) {
      setState(() {
        _usernameController.text = savedUser;
        _passwordController.text = savedPass;
        _rememberMe = true;
      });
    }
  }

  Future<void> _requestNotificationPermission() async {
    await Permission.notification.request();
  }

  void _login() async {
    if (_usernameController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى ملء جميع الحقول')));
      return;
    }

    setState(() => _isLoading = true);

    // إغلاق لوحة المفاتيح لحفظ الحالة
    TextInput.finishAutofillContext();

    String usernameInput = _usernameController.text.trim();
    String email = usernameInput.contains('@') ? usernameInput : "$usernameInput$_domain";
    email = email.toLowerCase();

    FirebaseHelper helper = FirebaseHelper();
    var user = await helper.login(email, _passwordController.text.trim());

    if (user != null) {
      try {
        String uid = user.uid;

        // ✅ حفظ أو مسح البيانات بناءً على خيار "تذكرني"
        SharedPreferences prefs = await SharedPreferences.getInstance();
        if (_rememberMe) {
          await prefs.setString('saved_username', _usernameController.text.trim());
          await prefs.setString('saved_password', _passwordController.text.trim());
          await prefs.setBool('remember_me', true);
        } else {
          await prefs.remove('saved_username');
          await prefs.remove('saved_password');
          await prefs.setBool('remember_me', false);
        }

        // جلب البيانات الإضافية
        var userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        String role = 'tech';
        String arabicName = '';

        if (userDoc.exists && userDoc.data() != null) {
          role = userDoc.data()!['role'] ?? 'tech';
          arabicName = userDoc.data()!['name'] ?? '';
        } else {
          var querySnapshot = await FirebaseFirestore.instance
              .collection('users')
              .where('email', isEqualTo: email)
              .get();
          if (querySnapshot.docs.isNotEmpty) {
            var data = querySnapshot.docs.first.data();
            role = data['role'] ?? 'tech';
            arabicName = data['name'] ?? '';
          }
        }

        await UserManager.saveUserData(uid, email, role, arabicName);
        await NotificationHelper.registerDevice();

      } catch (e) {
        print("⚠️ تحذير: $e");
      }

      if (!mounted) return;
      setState(() => _isLoading = false);

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainLayoutScreen()),
      );
    } else {
      setState(() => _isLoading = false);
      _showErrorDialog("فشل الدخول", "تأكد من اسم المستخدم وكلمة المرور.");
    }
  }

  void _showErrorDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("حسناً"))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 150,
                width: 150,
                decoration: const BoxDecoration(
                  image: DecorationImage(image: AssetImage('assets/logo.jpg'), fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 20),
              const Text("بوابة الموظفين", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
              const Text("Fly Net System", style: TextStyle(color: Colors.grey, fontSize: 16)),
              const SizedBox(height: 40),

              // ✅ استخدام AutofillGroup لدعم المتصفح
              AutofillGroup(
                child: Column(
                  children: [
                    TextField(
                      controller: _usernameController,
                      // ✅ تلميح للمتصفح أن هذا اسم مستخدم
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                          labelText: "اسم المستخدم",
                          hintText: "مثال: ali",
                          prefixIcon: const Icon(Icons.person_outline),
                          suffixText: _domain,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Colors.grey[50]
                      ),
                    ),
                    const SizedBox(height: 20),

                    TextField(
                      controller: _passwordController,
                      obscureText: _isObscure,
                      // ✅ تلميح للمتصفح أن هذا كلمة مرور
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _login(), // تسجيل دخول عند ضغط Enter
                      decoration: InputDecoration(
                          labelText: "كلمة المرور",
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                              icon: Icon(_isObscure ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _isObscure = !_isObscure)
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Colors.grey[50]
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // ✅ مربع اختيار "تذكرني"
              Row(
                children: [
                  Checkbox(
                    value: _rememberMe,
                    activeColor: Colors.blueAccent,
                    onChanged: (val) {
                      setState(() {
                        _rememberMe = val!;
                      });
                    },
                  ),
                  const Text("تذكر بياناتي للدخول السريع"),
                ],
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("تسجيل الدخول", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}