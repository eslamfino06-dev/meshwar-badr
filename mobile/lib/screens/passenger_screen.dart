import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class PassengerScreen extends StatefulWidget {
  const PassengerScreen({super.key});

  @override
  State<PassengerScreen> createState() => _PassengerScreenState();
}

class _PassengerScreenState extends State<PassengerScreen> {
  late IO.Socket socket;
  final List<String> badrLandmarks = [
    'الحي الأول',
    'الحي الثاني',
    'الحي الثالث',
    'الحي الرابع',
    'الحي الخامس',
    'الحي السادس',
    'الحي السابع',
    'جامعة بدر (BUC)',
    'الجامعة الروسية (ERU)',
    'جهاز مدينة بدر',
    'المنطقة الصناعية',
    'موقف بدر',
    'سكن مصر',
    'دار مصر',
  ];
  final pickupController = TextEditingController(text: 'موقعي الحالي (جاري التحديد...)');
  LatLng pickupLatLng = const LatLng(30.136, 30.715); // Badr City center fallback
  final dropoffController = TextEditingController(text: 'جامعة بدر (BUC)');
  final priceController = TextEditingController(text: '35');
  List<dynamic> offers = [];
  String status = 'جاهز لطلب رحلة داخل مدينة بدر';

  @override
  void initState() {
    super.initState();
    _detectCurrentLocation();
    socket = IO.io('http://10.0.2.2:3000', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
    });

    socket.on('ride:created', (_) {
      setState(() => status = 'جاري البحث عن كباتن...');
    });

    socket.on('ride:new_offer', (offer) {
      setState(() => offers.add(offer));
    });

    socket.on('ride:accepted', (ride) {
      setState(() {
        status = 'تم قبول العرض! الكابتن في الطريق إليك';
        offers.clear();
      });
    });

    socket.on('ride:completed', (_) {
      if (mounted) _showRatingDialog();
    });
  }

  void _showRatingDialog() {
    int selectedStars = 5;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('قيّم رحلتك مع الكابتن'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final star = i + 1;
              return IconButton(
                icon: Icon(
                  star <= selectedStars ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                  size: 32,
                ),
                onPressed: () => setDialogState(() => selectedStars = star),
              );
            }),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                socket.emit('ride:rate', {'stars': selectedStars});
                Navigator.pop(ctx);
              },
              child: const Text('إرسال التقييم'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _detectCurrentLocation() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition();
        if (!mounted) return;
        setState(() {
          pickupLatLng = LatLng(pos.latitude, pos.longitude);
          pickupController.text =
              'موقعي الحالي (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => pickupController.text = 'مدينة بدر (اضغط للتحديد على الخريطة)');
    }
  }

  Future<void> _openMapPicker() async {
    final picked = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(initialLocation: pickupLatLng),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        pickupLatLng = picked;
        pickupController.text =
            'موقع محدد (${picked.latitude.toStringAsFixed(4)}, ${picked.longitude.toStringAsFixed(4)})';
      });
    }
  }

  void requestRide() {
    setState(() => offers.clear());
    socket.emit('ride:create', {
      'passengerId': 'user_1',
      'pickup': pickupController.text,
      'dropoff': dropoffController.text,
      'offeredPrice': double.tryParse(priceController.text) ?? 50,
    });
  }

  @override
  void dispose() {
    socket.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: pickupLatLng,
            initialZoom: 15,
            onTap: (_, latLng) => setState(() {
              pickupLatLng = latLng;
              pickupController.text =
                  'موقع محدد (${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)})';
            }),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.meshwar.badr',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: pickupLatLng,
                  width: 50,
                  height: 50,
                  child: const Icon(Icons.location_pin, color: Colors.black, size: 44),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 20,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
              ),
              child: const Text('تعيين نقطة الإقلال  <', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ),
        Positioned(
          bottom: 95,
          left: 16,
          child: FloatingActionButton.small(
            backgroundColor: Colors.white,
            onPressed: _detectCurrentLocation,
            child: const Icon(Icons.near_me, color: Colors.black),
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12)],
            ),
            child: InkWell(
              onTap: _openRideBottomSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.search, color: Colors.black87),
                    SizedBox(width: 10),
                    Text('ما وجهتك وكم التكلفة؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openRideBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: pickupController,
              decoration: const InputDecoration(labelText: 'نقطة الانطلاق'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: dropoffController,
              decoration: const InputDecoration(labelText: 'الوجهة (مدينة بدر)'),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: badrLandmarks.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, index) => ActionChip(
                  label: Text(badrLandmarks[index], style: const TextStyle(fontSize: 12)),
                  onPressed: () => dropoffController.text = badrLandmarks[index],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'السعر المقترح (جنيه)'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                requestRide();
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F9D58), foregroundColor: Colors.white),
              child: const Text('اطلب رحلة الآن'),
            ),
          ],
        ),
      ),
    );
  }
}
