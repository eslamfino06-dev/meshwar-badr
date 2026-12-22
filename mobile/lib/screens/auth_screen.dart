import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final phoneController = TextEditingController();
  final nameController = TextEditingController();
  final emergencyPhoneController = TextEditingController();
  final otpController = TextEditingController();
  String? nationalIdImagePath;
  bool isDriver = false;
  bool isLoading = false;
  bool otpSent = false;
  String? _verificationId;

  Future<void> pickNationalIdPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.camera);
    if (picked != null && mounted) {
      setState(() => nationalIdImagePath = picked.path);
    }
  }

  Future<void> sendOtp() async {
    var phone = phoneController.text.trim();
    if (phone.isEmpty || nationalIdImagePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('من فضلك أدخل رقم الموبايل وصوّر البطاقة الشخصية')),
      );
      return;
    }

    // Format Egyptian number to +20
    if (phone.startsWith('0')) phone = '+2$phone';

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await FirebaseAuth.instance.signInWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!mounted) return;
          setState(() => isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('فشل إرسال الكود: ${e.message}')),
          );
        },
        codeSent: (String verificationId, int? resendToken) {
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            otpSent = true;
            isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إرسال كود التفعيل إلى رقم موبايلك')),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
          if (mounted) setState(() => isLoading = false);
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ: $e')),
      );
    }
  }

  Future<void> verifyAndLogin() async {
    final code = otpController.text.trim();
    if (code.length < 6 || _verificationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('من فضلك أدخل كود التفعيل المكون من 6 أرقام')),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: code,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('كود التفعيل غير صحيح')),
      );
      return;
    }

    final phone = phoneController.text.trim();

    setState(() => isLoading = true);

    try {
      await http
          .post(
            Uri.parse('http://10.0.2.2:3000/api/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phone': phone,
              'name': nameController.text.trim().isEmpty ? 'مستخدم' : nameController.text.trim(),
              'nationalIdImage': nationalIdImagePath ?? '',
              'emergencyPhone': emergencyPhoneController.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Allow offline UI testing if backend is not running yet
    }

    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('phone', phone);
    await prefs.setString('name', nameController.text.trim());
    await prefs.setString('nationalIdImage', nationalIdImagePath ?? '');
    await prefs.setBool('isDriver', isDriver);

    setState(() => isLoading = false);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => HomeSwitcher(initialDriverMode: isDriver),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تسجيل الدخول - مشوار بدر'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.directions_car, size: 72, color: Colors.green),
            const SizedBox(height: 16),
            const Text(
              'أهلاً بك في مشوار بدر',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'الاسم',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الموبايل (01xxxxxxxxx)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: Icon(
                  nationalIdImagePath != null ? Icons.check_circle : Icons.camera_alt,
                  color: nationalIdImagePath != null ? Colors.green : Colors.grey.shade700,
                ),
                title: const Text('صورة البطاقة الشخصية (للطوارئ والأمان)'),
                subtitle: Text(nationalIdImagePath != null ? 'تم تصوير البطاقة بنجاح' : 'اضغط لتصوير البطاقة'),
                onTap: pickNationalIdPhoto,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emergencyPhoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم موبايل للطوارئ (أحد الأقارب)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.emergency),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('عميل (راكب)')),
                    selected: !isDriver,
                    onSelected: (_) => setState(() => isDriver = false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('كابتن (سائق)')),
                    selected: isDriver,
                    onSelected: (_) => setState(() => isDriver = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (otpSent) ...[
              TextField(
                controller: otpController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'كود التفعيل (OTP)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 16),
            ],
            ElevatedButton(
              onPressed: isLoading ? null : (otpSent ? verifyAndLogin : sendOtp),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDriver ? Colors.indigo : Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(otpSent ? 'تأكيد الكود والدخول' : 'إرسال كود التفعيل', style: const TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }
}
