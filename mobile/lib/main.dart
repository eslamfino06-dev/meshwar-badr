import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/auth_screen.dart';
import 'screens/passenger_screen.dart';
import 'screens/driver_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyCjCBP_d5ds8g9fvuKdisXfKSKthKvk1jc',
        appId: '1:835014509147:android:90fc22ebce14a9a631b57e',
        messagingSenderId: '835014509147',
        projectId: 'meshwar-badr',
      ),
    );
  } catch (_) {}
  final prefs = await SharedPreferences.getInstance();
  final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
  final isDriver = prefs.getBool('isDriver') ?? false;
  _requestGpsOnStartup();
  runApp(SmartRideApp(isLoggedIn: isLoggedIn, isDriver: isDriver));
}

Future<void> _requestGpsOnStartup() async {
  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      await Geolocator.requestPermission();
    }
  } catch (_) {}
}

class SmartRideApp extends StatelessWidget {
  final bool isLoggedIn;
  final bool isDriver;

  const SmartRideApp({super.key, this.isLoggedIn = false, this.isDriver = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مشوار بدر - كيوت',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F9D58),
          secondary: const Color(0xFFF59E0B),
        ),
        useMaterial3: true,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.grey.shade50,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.symmetric(vertical: 14),
            elevation: 2,
          ),
        ),
      ),
      home: isLoggedIn ? HomeSwitcher(initialDriverMode: isDriver) : const AuthScreen(),
    );
  }
}

class HomeSwitcher extends StatefulWidget {
  final bool initialDriverMode;
  const HomeSwitcher({super.key, this.initialDriverMode = false});

  @override
  State<HomeSwitcher> createState() => _HomeSwitcherState();
}

class _HomeSwitcherState extends State<HomeSwitcher> {
  late bool isDriverMode;

  @override
  void initState() {
    super.initState();
    isDriverMode = widget.initialDriverMode;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(
                color: isDriverMode ? Colors.indigo : const Color(0xFF0F9D58),
              ),
              accountName: const Text('مستخدم مشوار بدر', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              accountEmail: const Text('⭐ 5.00 (0)'),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 40, color: Colors.grey),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.directions_car),
              title: const Text('المدينة (بدر)'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('سجل الطلبات'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('سجل الطلبات'),
                    content: const Text('لا توجد رحلات سابقة حتى الآن داخل مدينة بدر.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسناً')),
                    ],
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_none),
              title: const Text('الإشعارات'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('الإشعارات والعروض'),
                    content: const Text('أهلاً بك في مشوار بدر 🛺\nترقبوا عروض وخصومات الشركة داخل مدينة بدر قريباً!'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسناً')),
                    ],
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.support_agent),
              title: const Text('الدعم (واتساب)'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('الدعم الفني'),
                    content: const Text('سيتم تحويلك لشات الدعم الفني عبر واتساب فور ربط رقم الشركة.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسناً')),
                    ],
                  ),
                );
              },
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDriverMode ? Colors.green : const Color(0xFFC4F000),
                    foregroundColor: isDriverMode ? Colors.white : Colors.black,
                  ),
                  onPressed: () {
                    setState(() => isDriverMode = !isDriverMode);
                    Navigator.pop(context);
                  },
                  child: Text(
                    isDriverMode ? 'التبديل لوضع العميل' : 'وضع السائق',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      appBar: AppBar(
        title: Text(isDriverMode ? 'وضع الكابتن (السائق)' : 'وضع العميل (الراكب)'),
        backgroundColor: isDriverMode ? Colors.indigo : Colors.green,
        foregroundColor: Colors.white,
        actions: [
          Row(
            children: [
              Text(isDriverMode ? 'كابتن' : 'عميل'),
              Switch(
                value: isDriverMode,
                activeColor: Colors.white,
                onChanged: (val) => setState(() => isDriverMode = val),
              ),
            ],
          ),
        ],
      ),
      body: isDriverMode ? const DriverScreen() : const PassengerScreen(),
    );
  }
}
