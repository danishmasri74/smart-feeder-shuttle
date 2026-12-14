import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models.dart';

/// Collection references and read-only streams. Queries use a single equality
/// filter and are sorted in the app, so no composite indexes are needed.
class Db {
  static final fs = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get users => fs.collection('users');
  static CollectionReference<Map<String, dynamic>> get wallets => fs.collection('wallets');
  static CollectionReference<Map<String, dynamic>> get vehicles => fs.collection('vehicles');
  static CollectionReference<Map<String, dynamic>> get routes => fs.collection('routes');
  static CollectionReference<Map<String, dynamic>> get trips => fs.collection('trips');
  static CollectionReference<Map<String, dynamic>> get bookings => fs.collection('bookings');
  static CollectionReference<Map<String, dynamic>> get boardings => fs.collection('boardings');
  static CollectionReference<Map<String, dynamic>> get transactions => fs.collection('transactions');
  static CollectionReference<Map<String, dynamic>> get payouts => fs.collection('payouts');
  static CollectionReference<Map<String, dynamic>> get notifications => fs.collection('notifications');
  static CollectionReference<Map<String, dynamic>> get incidents => fs.collection('incidents');
  static CollectionReference<Map<String, dynamic>> get scanAttempts => fs.collection('scanAttempts');

  static String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  static String tripId(String routeId, DateTime departure) => '${routeId}_${DateFormat('yyyyMMdd_HHmm').format(departure)}';

  // ---------- streams ----------
  static Stream<AppUser?> user(String uid) => users.doc(uid).snapshots().map((d) => d.exists ? AppUser.from(d) : null);
  static Stream<Wallet> wallet(String uid) => wallets.doc(uid).snapshots().map(Wallet.from);
  static Stream<Vehicle?> vehicle(String? id) =>
      id == null ? Stream.value(null) : vehicles.doc(id).snapshots().map((d) => d.exists ? Vehicle.from(d) : null);

  static Stream<List<RouteInfo>> allRoutes() =>
      routes.snapshots().map((s) => s.docs.map(RouteInfo.from).toList()..sort((a, b) => a.sort.compareTo(b.sort)));

  static Stream<List<Trip>> tripsOn(DateTime day) => trips
      .where('date', isEqualTo: dateKey(day))
      .snapshots()
      .map((s) => s.docs.map(Trip.from).toList()..sort((a, b) => a.departureAt.compareTo(b.departureAt)));

  static Stream<Trip?> trip(String id) => trips.doc(id).snapshots().map((d) => d.exists ? Trip.from(d) : null);

  static Stream<List<Trip>> tripsWithStatus(String status) =>
      trips.where('status', isEqualTo: status).snapshots().map((s) => s.docs.map(Trip.from).toList()..sort((a, b) => a.departureAt.compareTo(b.departureAt)));

  static Stream<List<Trip>> driverTrips(String uid) => trips
      .where('driverId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(Trip.from).toList()..sort((a, b) => b.departureAt.compareTo(a.departureAt)));

  static Stream<List<Booking>> studentBookings(String uid) => bookings
      .where('studentId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(Booking.from).toList()..sort((a, b) => a.departureAt.compareTo(b.departureAt)));

  static Stream<List<Booking>> tripBookings(String tripId) => bookings
      .where('tripId', isEqualTo: tripId)
      .snapshots()
      .map((s) => s.docs.map(Booking.from).toList()..sort((a, b) => a.seatNo.compareTo(b.seatNo)));

  static Stream<Booking?> booking(String id) => bookings.doc(id).snapshots().map((d) => d.exists ? Booking.from(d) : null);

  static Stream<List<Txn>> userTxns(String uid) => transactions
      .where('uid', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(Txn.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  static Stream<List<Txn>> recentTxns({int limit = 60}) => transactions
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(Txn.from).toList());

  static Stream<List<Payout>> driverPayouts(String uid) => payouts
      .where('driverId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(Payout.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  static Stream<List<Payout>> allPayouts() =>
      payouts.snapshots().map((s) => s.docs.map(Payout.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  static Stream<List<AppNotification>> userNotifications(String uid) => notifications
      .where('uid', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(AppNotification.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  static Stream<List<AppUser>> usersWithRole(Role role) =>
      users.where('role', isEqualTo: role.name).snapshots().map((s) => s.docs.map(AppUser.from).toList()..sort((a, b) => a.name.compareTo(b.name)));

  static Stream<List<Vehicle>> allVehicles() => vehicles.snapshots().map((s) => s.docs.map(Vehicle.from).toList());

  static Stream<List<Incident>> openIncidents() => incidents
      .where('status', isEqualTo: 'open')
      .snapshots()
      .map((s) => s.docs.map(Incident.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
}
