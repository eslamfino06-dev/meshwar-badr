import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'map_picker_screen.dart';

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
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: pickupController,
            readOnly: true,
            onTap: _openMapPicker,
            decoration: const InputDecoration(
              labelText: 'نقطة الانطلاق (اضغط لتحديد موقعك أو لشخص آخر)',
              suffixIcon: Icon(Icons.map, color: Colors.green),
            ),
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
              itemBuilder: (context, index) {
                final place = badrLandmarks[index];
                return ActionChip(
                  label: Text(place, style: const TextStyle(fontSize: 12)),
                  onPressed: () => setState(() => dropoffController.text = place),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: priceController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'السعر المقترح (جنيه)'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: requestRide,
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            child: const Text('اطلب رحلة الآن'),
          ),
          const SizedBox(height: 12),
          Text('الحالة: $status', style: const TextStyle(fontWeight: FontWeight.bold)),
          const Divider(),
          const Text('عروض الكباتن:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Expanded(
            child: ListView.builder(
              itemCount: offers.length,
              itemBuilder: (context, index) {
                final offer = offers[index];
                return Card(
                  child: ListTile(
                    title: Text('${offer['driverName']} - ${offer['price']} جنيه'),
                    subtitle: Text('يصل خلال ${offer['etaMinutes']} دقائق'),
                    trailing: ElevatedButton(
                      onPressed: () => socket.emit('ride:accept_offer', {
                        'rideId': offer['rideId'] ?? '',
                        'offerId': offer['id'],
                      }),
                      child: const Text('قبول'),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
