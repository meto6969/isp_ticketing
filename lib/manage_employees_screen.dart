import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class ManageEmployeesScreen extends StatefulWidget {
  const ManageEmployeesScreen({super.key});

  @override
  State<ManageEmployeesScreen> createState() => _ManageEmployeesScreenState();
}

class _ManageEmployeesScreenState extends State<ManageEmployeesScreen> {
  bool _isLoading = false;

  // دالة إضافة موظف جديد (باستخدام اتصال ثانوي لعدم طرد المدير)
  Future<void> _addEmployee(String name, String email, String password, String role) async {
    setState(() => _isLoading = true);
    FirebaseApp? secondaryApp;
    try {
      // 1. إنشاء اتصال ثانوي بفايربيس
      secondaryApp = await Firebase.initializeApp(
        name: 'SecondaryApp',
        options: Firebase.app().options,
      );

      // 2. إنشاء المستخدم في Authentication باستخدام الاتصال الثانوي
      UserCredential userCredential = await FirebaseAuth.instanceFor(app: secondaryApp)
          .createUserWithEmailAndPassword(email: email, password: password);

      // 3. إضافة بيانات الموظف في Firestore (باستخدام الـ UID الجديد)
      await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
        'name': name,
        'email': email,
        'role': role, // 'tech' or 'admin'
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        Navigator.pop(context); // إغلاق الديالوج
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تمت إضافة الموظف بنجاح ✅"), backgroundColor: Colors.green));
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) _showError("خطأ في المصادقة: ${e.message}");
    } catch (e) {
      if (mounted) _showError("حدث خطأ: $e");
    } finally {
      // 4. تنظيف وحذف الاتصال الثانوي
      await secondaryApp?.delete();
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // دالة حذف الموظف (من قاعدة البيانات فقط)
  // ملاحظة: هذا يمنعه من الدخول للتطبيق، لكن الحساب يبقى في Auth (يتطلب حذفه من الكونسول نهائياً)
  Future<void> _deleteEmployee(String uid, String name) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("تأكيد الحذف"),
        content: Text("هل أنت متأكد من حذف الموظف ($name)؟\nلن يتمكن من الدخول للنظام بعد الآن."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance.collection('users').doc(uid).delete();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم حذف الموظف"), backgroundColor: Colors.orange));
            },
            child: const Text("حذف"),
          ),
        ],
      ),
    );
  }

  void _showAddDialog() {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final passController = TextEditingController();
    String selectedRole = 'tech'; // الافتراضي فني

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("إضافة موظف جديد"),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "الاسم الكامل", prefixIcon: Icon(Icons.person)),
                  validator: (v) => v!.isEmpty ? "مطلوب" : null,
                ),
                TextFormField(
                  controller: emailController,
                  decoration: const InputDecoration(labelText: "البريد الإلكتروني", prefixIcon: Icon(Icons.email)),
                  validator: (v) => v!.contains("@") ? null : "بريد غير صحيح",
                ),
                TextFormField(
                  controller: passController,
                  decoration: const InputDecoration(labelText: "كلمة المرور", prefixIcon: Icon(Icons.lock)),
                  obscureText: true,
                  validator: (v) => v!.length < 6 ? "كلمة المرور ضعيفة" : null,
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: const InputDecoration(labelText: "الصلاحية", border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'tech', child: Text("فني (Technician)")),
                    DropdownMenuItem(value: 'admin', child: Text("مدير (Admin)")),
                  ],
                  onChanged: (v) => selectedRole = v!,
                )
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                _addEmployee(nameController.text, emailController.text, passController.text, selectedRole);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
            child: const Text("إضافة"),
          ),
        ],
      ),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("إدارة الموظفين"), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      backgroundColor: Colors.grey[100],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading ? null : _showAddDialog,
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        icon: _isLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white)) : const Icon(Icons.person_add),
        label: const Text("موظف جديد"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').orderBy('role').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("لا يوجد موظفين"));

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              var data = doc.data() as Map<String, dynamic>;
              bool isAdmin = data['role'] == 'admin';

              return Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isAdmin ? Colors.purple[100] : Colors.teal[100],
                    child: Icon(isAdmin ? Icons.admin_panel_settings : Icons.engineering, color: isAdmin ? Colors.purple : Colors.teal),
                  ),
                  title: Text(data['name'] ?? "بدون اسم", style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("${data['email']}\n${isAdmin ? 'مدير النظام' : 'فني ميداني'}"),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _deleteEmployee(doc.id, data['name']),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}