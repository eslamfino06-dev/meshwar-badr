const express = require('express');
const http = require('http');
const { Server } = require('socket.io');
const cors = require('cors');

const app = express();
app.use(cors());
app.use(express.json());

const server = http.createServer(app);
const io = new Server(server, {
  cors: { origin: '*' }
});

// In-memory store for MVP (replace with PostgreSQL + Redis in production)
const users = new Map(); // phone -> { id, phone, name, role: 'passenger' | 'driver', isDriverVerified }
const activeRides = new Map(); // rideId -> { id, passengerId, pickup, dropoff, offeredPrice, status, offers: [] }
const onlineDrivers = new Map(); // socketId -> { driverId, lat, lng }

// Health check
app.get('/', (req, res) => {
  res.json({ status: 'ok', message: 'Smart Ride API (Badr City) is running' });
});

// Badr City Geofence & Landmarks
const BADR_CITY_CENTER = { lat: 30.136, lng: 30.715 };
const BADR_RADIUS_KM = 10;

const badrLandmarks = [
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
  'دار مصر'
];

app.get('/api/locations/badr', (req, res) => {
  res.json({ center: BADR_CITY_CENTER, radiusKm: BADR_RADIUS_KM, landmarks: badrLandmarks });
});

// Auth: Login / Register with phone + required nationalId
app.post('/api/auth/login', (req, res) => {
  const { phone, name, nationalId, emergencyPhone } = req.body;
  if (!phone || !nationalId) {
    return res.status(400).json({ error: 'رقم الموبايل والرقم القومي مطلوبان' });
  }

  let user = users.get(phone);
  if (!user) {
    user = {
      id: `user_${Date.now()}`,
      phone,
      name: name || 'مستخدم جديد',
      nationalId: nationalId || '',
      emergencyPhone: emergencyPhone || '',
      role: 'passenger', // Default role
      driverStatus: 'none', // none | pending | approved | rejected
      isDriverVerified: false
    };
    users.set(phone, user);
  }
  res.json({ user });
});

// Switch Role (Passenger <-> Driver)
app.post('/api/user/switch-role', (req, res) => {
  const { phone, targetRole } = req.body;
  const user = users.get(phone);
  if (!user) return res.status(404).json({ error: 'User not found' });

  if (targetRole === 'driver' && user.driverStatus !== 'approved') {
    return res.status(403).json({
      error: 'حساب الكابتن غير مفعل بعد. في انتظار موافقة الإدارة.',
      driverStatus: user.driverStatus
    });
  }
  user.role = targetRole;
  res.json({ user });
});

// Driver Verification (Qute info & serial number) - Pending Admin Approval
app.post('/api/driver/verify', (req, res) => {
  const { phone, carModel, serialNumber } = req.body;
  const user = users.get(phone);
  if (user) {
    user.driverStatus = 'pending';
    user.isDriverVerified = false;
    user.carModel = carModel || 'بجاج كيوت (Qute)';
    user.serialNumber = serialNumber;
  }
  res.json({ status: 'pending', message: 'تم إرسال بياناتك بنجاح وفي انتظار موافقة الإدارة' });
});

// Admin: List pending drivers
app.get('/api/admin/pending-drivers', (req, res) => {
  const pending = Array.from(users.values()).filter((u) => u.driverStatus === 'pending');
  res.json({ pendingDrivers: pending });
});

// Admin: Approve or reject a driver
app.post('/api/admin/approve-driver', (req, res) => {
  const { phone, approve } = req.body;
  const user = users.get(phone);
  if (!user) return res.status(404).json({ error: 'User not found' });

  user.driverStatus = approve ? 'approved' : 'rejected';
  user.isDriverVerified = Boolean(approve);
  res.json({ user });
});

// Admin: View all rides with passenger & driver details
app.get('/api/admin/rides', (req, res) => {
  res.json({ rides: Array.from(activeRides.values()) });
});

// Real-time WebSocket Engine
io.on('connection', (socket) => {
  console.log(`Connected: ${socket.id}`);

  // Driver goes online and updates location
  socket.on('driver:online', ({ driverId, lat, lng }) => {
    onlineDrivers.set(socket.id, { driverId, lat, lng });
    socket.join('drivers');
    console.log(`Driver ${driverId} is online at (${lat}, ${lng})`);
  });

  // Passenger creates a ride request with a proposed price
  socket.on('ride:create', (rideData) => {
    const ride = {
      id: `ride_${Date.now()}`,
      ...rideData,
      status: 'searching', // searching | accepted | in_progress | completed
      offers: []
    };
    activeRides.set(ride.id, ride);
    socket.join(`ride:${ride.id}`);

    // Broadcast to all online drivers
    io.to('drivers').emit('ride:new_request', ride);
    socket.emit('ride:created', ride);
  });

  // Driver sends a price offer (accepts passenger price or counter-offers)
  socket.on('ride:send_offer', ({ rideId, driverId, driverName, price, etaMinutes }) => {
    const ride = activeRides.get(rideId);
    if (!ride || ride.status !== 'searching') return;

    const offer = {
      id: `offer_${Date.now()}`,
      driverId,
      driverName,
      price,
      etaMinutes
    };
    ride.offers.push(offer);

    // Notify the passenger in real-time
    io.to(`ride:${rideId}`).emit('ride:new_offer', offer);
  });

  // Passenger accepts a driver's offer
  socket.on('ride:accept_offer', ({ rideId, offerId }) => {
    const ride = activeRides.get(rideId);
    if (!ride) return;

    const acceptedOffer = ride.offers.find((o) => o.id === offerId);
    if (!acceptedOffer) return;

    ride.status = 'accepted';
    ride.acceptedOffer = acceptedOffer;

    io.to(`ride:${rideId}`).emit('ride:accepted', ride);
    io.to('drivers').emit('ride:taken', { rideId, driverId: acceptedOffer.driverId });
  });

  socket.on('disconnect', () => {
    onlineDrivers.delete(socket.id);
    console.log(`Disconnected: ${socket.id}`);
  });
});

const PORT = process.env.PORT || 3000;
server.listen(PORT, () => {
  console.log(`Smart Ride Backend running on http://localhost:${PORT}`);
});
