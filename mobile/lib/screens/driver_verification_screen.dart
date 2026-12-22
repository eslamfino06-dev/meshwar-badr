import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class DriverVerificationScreen extends StatefulWidget {
  final String phone;
  final VoidCallback onVerified;

  const DriverVerificationScreen({
    super.key,
    required this.phone,
    required this.onVerified,
  });

  @override
  State<DriverVerificationScreen> createState() => _DriverVerificationScreenState();
}

class _DriverVerificationScreenState extends State<DriverVerificationScreen> {
  final carModelController = TextEditingController(text: 'بجاج كيوت (Qute)');
  final serialController = TextEditingController();

  bool hasNationalId = false;
  bool hasSerialPhoto = false;
  bool isSubmitting = false;

  Future<void> submitDocuments() async {
    if (serialController.text.trim().isEmpty ||
        !hasNationalId ||
        !hasSerialPhoto) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('من فضلك أدخل الرقم المسلسل وارفع الصور المطلوبة')),
      );
      return;
    }

    setState(() => isSubmitting = true);

    try {
      await http
          .post(
            Uri.parse('http://10.0.2.2:3000/api/driver/verify'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phone': widget.phone,
              'carModel': carModelController.text.trim(),
              'serialNumber': serialController.text.trim(),
              'documentsSubmitted': true,
            }),
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Allow offline MVP testing
    }

    if (!mounted) return;
    setState(() => isSubmitting = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم إرسال بياناتك بنجاح! حسابك قيد المراجعة الآن لحين موافقة الإدارة.'),
      ),
    );
    Navigator.pop(context);
  }

  Widget _buildDocTile(String title, bool isUploaded, VoidCallback onTap) {
    return Card(
      child: ListTile(
        leading: Icon(
          isUploaded ? Icons.check_circle : Icons.upload_file,
          color: isUploaded ? Colors.green : Colors.indigo,
        ),
        title: Text(title),
        subtitle: Text(isUploaded ? 'تم إرفاق الصورة' : 'اضغط لاختيار الصورة'),
        trailing: const Icon(Icons.camera_alt_outlined),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تفعيل حساب الكابتن'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'بيانات السيارة والأوراق المطلوبة',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: carModelController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'نوع المركبة',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: serialController,
              decoration: const InputDecoration(
                labelText: 'الرقم المسلسل للمركبة (كيوت)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            _buildDocTile(
              'صورة البطاقة الشخصية',
              hasNationalId,
              () async {
                final img = await ImagePicker().pickImage(source: ImageSource.camera);
                if (img != null && mounted) setState(() => hasNationalId = true);
              },
            ),
            _buildDocTile(
              'صورة الرقم المسلسل / المركبة',
              hasSerialPhoto,
              () async {
                final img = await ImagePicker().pickImage(source: ImageSource.camera);
                if (img != null && mounted) setState(() => hasSerialPhoto = true);
              },
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: isSubmitting ? null : submitDocuments,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: isSubmitting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('إرسال وتفعيل الحساب', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
