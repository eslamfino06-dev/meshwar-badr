import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> {
  late IO.Socket socket;
  List<dynamic> incomingRides = [];
  bool isOnline = false;

  @override
  void initState() {
    super.initState();
    socket = IO.io('http://10.0.2.2:3000', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
    });

    socket.on('ride:new_request', (ride) {
      setState(() => incomingRides.add(ride));
    });

    socket.on('ride:taken', (data) {
      setState(() {
        incomingRides.removeWhere((r) => r['id'] == data['rideId']);
      });
    });
  }

  void toggleOnline() {
    setState(() => isOnline = !isOnline);
    if (isOnline) {
      socket.emit('driver:online', {'driverId': 'driver_1', 'lat': 30.0444, 'lng': 31.2357});
    }
  }

  void sendOffer(dynamic ride, double price) {
    socket.emit('ride:send_offer', {
      'rideId': ride['id'],
      'driverId': 'driver_1',
      'driverName': 'كابتن أحمد',
      'price': price,
      'etaMinutes': 4,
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
          ElevatedButton(
            onPressed: toggleOnline,
            style: ElevatedButton.styleFrom(
              backgroundColor: isOnline ? Colors.red : Colors.indigo,
              foregroundColor: Colors.white,
            ),
            child: Text(isOnline ? 'إيقاف استقبال الطلبات' : 'ابدأ العمل (Online)'),
          ),
          const SizedBox(height: 16),
          const Text('طلبات الرحلات القريبة:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Expanded(
            child: ListView.builder(
              itemCount: incomingRides.length,
              itemBuilder: (context, index) {
                final ride = incomingRides[index];
                final price = (ride['offeredPrice'] as num).toDouble();
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('من: ${ride['pickup']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('إلى: ${ride['dropoff']}'),
                        Text('السعر المقترح: $price جنيه', style: const TextStyle(color: Colors.green)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ElevatedButton(
                              onPressed: () => sendOffer(ride, price),
                              child: Text('قبول ($price ج)'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => sendOffer(ride, price + 15),
                              child: Text('عرض (${price + 15} ج)'),
                            ),
                          ],
                        ),
                      ],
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
