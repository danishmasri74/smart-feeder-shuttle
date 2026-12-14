import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _dt(dynamic v) => v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
DateTime? _dtn(dynamic v) => v is Timestamp ? v.toDate() : null;
double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;

enum Role { student, driver, admin }

Role roleFrom(String? s) => Role.values.firstWhere((r) => r.name == s, orElse: () => Role.student);

/// USER in the ERD. One document per Firebase Auth account.
class AppUser {
  final String id, name, email, studentId, status, phone;
  final Role role;
  final bool available, emailVerified;
  final String? vehicleId;
  AppUser({required this.id, required this.name, required this.email, required this.role, this.studentId = '', this.status = 'active', this.phone = '', this.available = false, this.emailVerified = false, this.vehicleId});
  factory AppUser.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return AppUser(
      id: d.id,
      name: m['name'] ?? '',
      email: m['email'] ?? '',
      role: roleFrom(m['role']),
      studentId: m['studentId'] ?? '',
      status: m['status'] ?? 'active',
      phone: m['phone'] ?? '',
      available: m['available'] == true,
      emailVerified: m['emailVerified'] == true,
      vehicleId: m['vehicleId'],
    );
  }
  bool get isActive => status == 'active';
}

/// WALLET: balance is total credit, reserved is the part held for bookings.
class Wallet {
  final double balance, reserved;
  Wallet(this.balance, this.reserved);
  factory Wallet.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Wallet(_d(m['balance']), _d(m['reserved']));
  }
  double get available => balance - reserved;
}

class Vehicle {
  final String id, ownerId, plate, model, permitStatus;
  final int capacity;
  final Map<String, bool> documents;
  final DateTime? insuranceExpiry;
  Vehicle({required this.id, required this.ownerId, required this.plate, required this.model, required this.capacity, required this.permitStatus, required this.documents, this.insuranceExpiry});
  factory Vehicle.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Vehicle(
      id: d.id,
      ownerId: m['ownerId'] ?? '',
      plate: m['plate'] ?? '',
      model: m['model'] ?? '',
      capacity: _i(m['capacity']) == 0 ? 4 : _i(m['capacity']),
      permitStatus: m['permitStatus'] ?? 'pending',
      documents: Map<String, bool>.from(m['documents'] ?? {}),
      insuranceExpiry: _dtn(m['insuranceExpiry']),
    );
  }
}

/// ROUTE: one direction of a fixed feeder connection, with its rules.
class RouteInfo {
  final String id, name, shortLabel, origin, destination, pickup, dropoff;
  final double fare, commissionPct;
  final int minPassengers, maxSeats, cutoffMinutes, qrSeconds, sort;
  final List<String> departureTimes;
  final bool active;
  RouteInfo({required this.id, required this.name, required this.shortLabel, required this.origin, required this.destination, required this.pickup, required this.dropoff, required this.fare, required this.commissionPct, required this.minPassengers, required this.maxSeats, required this.cutoffMinutes, required this.qrSeconds, required this.departureTimes, required this.active, required this.sort});
  factory RouteInfo.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return RouteInfo(
      id: d.id,
      name: m['name'] ?? '',
      shortLabel: m['shortLabel'] ?? m['destination'] ?? '',
      origin: m['origin'] ?? '',
      destination: m['destination'] ?? '',
      pickup: m['pickup'] ?? '',
      dropoff: m['dropoff'] ?? '',
      fare: _d(m['fare']),
      commissionPct: _d(m['commissionPct']),
      minPassengers: _i(m['minPassengers']),
      maxSeats: _i(m['maxSeats']),
      cutoffMinutes: _i(m['cutoffMinutes']),
      qrSeconds: _i(m['qrSeconds']) == 0 ? 60 : _i(m['qrSeconds']),
      departureTimes: List<String>.from(m['departureTimes'] ?? [])..sort(),
      active: m['active'] == true,
      sort: _i(m['sort']),
    );
  }
}

/// TRIP: one departure of one route on one day. Created when the first student books.
class Trip {
  final String id, routeId, origin, destination, pickup, dropoff, date, time, status;
  final DateTime departureAt;
  final double fare, commissionPct;
  final int capacity, minPassengers, cutoffMinutes, boardedCount;
  final List<int> takenSeats;
  final List<String> rejectedBy;
  final String? driverId, driverName, plate, vehicleModel;
  final DateTime? startedAt, completedAt;
  Trip({required this.id, required this.routeId, required this.origin, required this.destination, required this.pickup, required this.dropoff, required this.date, required this.time, required this.status, required this.departureAt, required this.fare, required this.commissionPct, required this.capacity, required this.minPassengers, required this.cutoffMinutes, required this.boardedCount, required this.takenSeats, required this.rejectedBy, this.driverId, this.driverName, this.plate, this.vehicleModel, this.startedAt, this.completedAt});
  factory Trip.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Trip(
      id: d.id,
      routeId: m['routeId'] ?? '',
      origin: m['origin'] ?? '',
      destination: m['destination'] ?? '',
      pickup: m['pickup'] ?? '',
      dropoff: m['dropoff'] ?? '',
      date: m['date'] ?? '',
      time: m['time'] ?? '',
      status: m['status'] ?? 'open',
      departureAt: _dt(m['departureAt']),
      fare: _d(m['fare']),
      commissionPct: _d(m['commissionPct']),
      capacity: _i(m['capacity']),
      minPassengers: _i(m['minPassengers']),
      cutoffMinutes: _i(m['cutoffMinutes']),
      boardedCount: _i(m['boardedCount']),
      takenSeats: List<int>.from((m['takenSeats'] ?? []).map((e) => (e as num).toInt())),
      rejectedBy: List<String>.from(m['rejectedBy'] ?? []),
      driverId: m['driverId'],
      driverName: m['driverName'],
      plate: m['plate'],
      vehicleModel: m['vehicleModel'],
      startedAt: _dtn(m['startedAt']),
      completedAt: _dtn(m['completedAt']),
    );
  }
  int get booked => takenSeats.length;
  int get seatsLeft => capacity - booked;
  DateTime get cutoffAt => departureAt.subtract(Duration(minutes: cutoffMinutes));
  bool get hasDriver => driverId != null;
  String get route => '$origin → $destination';
}

/// Trip lifecycle values stored in trips/{id}.status
class TripStatus {
  static const open = 'open'; // fewer than minimum bookings
  static const ready = 'ready'; // minimum reached, waiting for a driver
  static const confirmed = 'confirmed'; // driver accepted, boarding allowed
  static const inProgress = 'inProgress';
  static const completed = 'completed';
  static const expired = 'expired'; // cutoff passed without minimum or driver
}

/// BOOKING: a student's seat. Id is tripId_uid so a student can't book the same trip twice.
class Booking {
  final String id, tripId, studentId, studentName, status, origin, destination, time;
  final double fare;
  final int seatNo;
  final DateTime departureAt, createdAt;
  final String? qrToken;
  final DateTime? qrExpiresAt, boardedAt;
  Booking({required this.id, required this.tripId, required this.studentId, required this.studentName, required this.status, required this.origin, required this.destination, required this.time, required this.fare, required this.seatNo, required this.departureAt, required this.createdAt, this.qrToken, this.qrExpiresAt, this.boardedAt});
  factory Booking.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Booking(
      id: d.id,
      tripId: m['tripId'] ?? '',
      studentId: m['studentId'] ?? '',
      studentName: m['studentName'] ?? '',
      status: m['status'] ?? 'held',
      origin: m['origin'] ?? '',
      destination: m['destination'] ?? '',
      time: m['time'] ?? '',
      fare: _d(m['fare']),
      seatNo: _i(m['seatNo']),
      departureAt: _dt(m['departureAt']),
      createdAt: _dt(m['createdAt']),
      qrToken: m['qrToken'],
      qrExpiresAt: _dtn(m['qrExpiresAt']),
      boardedAt: _dtn(m['boardedAt']),
    );
  }
  bool get isActive => status == BookingStatus.held || status == BookingStatus.confirmed;
  String get route => '$origin → $destination';
}

class BookingStatus {
  static const held = 'held';
  static const confirmed = 'confirmed';
  static const boarded = 'boarded';
  static const cancelled = 'cancelled';
  static const released = 'released';
  static const noShow = 'noShow';
}

/// TRANSACTION: append-only ledger entry. Id doubles as the idempotency key.
class Txn {
  final String id, uid, type, note;
  final String? bookingId;
  final double amount;
  final DateTime createdAt;
  Txn({required this.id, required this.uid, required this.type, required this.note, required this.amount, required this.createdAt, this.bookingId});
  factory Txn.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Txn(id: d.id, uid: m['uid'] ?? '', type: m['type'] ?? '', note: m['note'] ?? '', amount: _d(m['amount']), createdAt: _dt(m['createdAt']), bookingId: m['bookingId']);
  }
}

class TxnType {
  static const topup = 'topup';
  static const hold = 'hold';
  static const release = 'release';
  static const fare = 'fare';
  static const refund = 'refund';
  static const fee = 'fee';
}

/// PAYOUT: settlement record for one completed trip.
class Payout {
  final String id, tripId, driverId, status, label;
  final double gross, driverShare, platformShare;
  final int boardings;
  final DateTime createdAt;
  Payout({required this.id, required this.tripId, required this.driverId, required this.status, required this.label, required this.gross, required this.driverShare, required this.platformShare, required this.boardings, required this.createdAt});
  factory Payout.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Payout(
      id: d.id,
      tripId: m['tripId'] ?? d.id,
      driverId: m['driverId'] ?? '',
      status: m['status'] ?? 'pending',
      label: m['label'] ?? '',
      gross: _d(m['gross']),
      driverShare: _d(m['driverShare']),
      platformShare: _d(m['platformShare']),
      boardings: _i(m['boardings']),
      createdAt: _dt(m['createdAt']),
    );
  }
}

class AppNotification {
  final String id, title, body, link;
  final bool read;
  final DateTime createdAt;
  AppNotification({required this.id, required this.title, required this.body, required this.link, required this.read, required this.createdAt});
  factory AppNotification.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return AppNotification(id: d.id, title: m['title'] ?? '', body: m['body'] ?? '', link: m['link'] ?? '', read: m['read'] == true, createdAt: _dt(m['createdAt']));
  }
}

/// Incident / problem report, also used for refund requests.
class Incident {
  final String id, reporterId, reporterName, category, description, status;
  final String? tripId, bookingId, tripLabel;
  final DateTime createdAt;
  Incident({required this.id, required this.reporterId, required this.reporterName, required this.category, required this.description, required this.status, required this.createdAt, this.tripId, this.bookingId, this.tripLabel});
  factory Incident.from(DocumentSnapshot d) {
    final m = d.data() as Map<String, dynamic>? ?? {};
    return Incident(
      id: d.id,
      reporterId: m['reporterId'] ?? '',
      reporterName: m['reporterName'] ?? '',
      category: m['category'] ?? '',
      description: m['description'] ?? '',
      status: m['status'] ?? 'open',
      createdAt: _dt(m['createdAt']),
      tripId: m['tripId'],
      bookingId: m['bookingId'],
      tripLabel: m['tripLabel'],
    );
  }
  bool get isRefundRequest => category == 'Wrong charge' || category == 'Driver no-show';
}
