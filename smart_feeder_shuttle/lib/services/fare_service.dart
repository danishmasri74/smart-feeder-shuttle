import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../models.dart';
import '../theme.dart' show AppError, rm, students;
import 'db.dart';

class InsufficientCredit extends AppError {
  final double available, needed;
  InsufficientCredit(this.available, this.needed) : super('Not enough credit');
}

enum ScanKind { accepted, duplicate, expired, wrongTrip, full, invalid }

class ScanResult {
  final ScanKind kind;
  final String message;
  final String? studentName, bookingId, txnId;
  final int? seatNo;
  final DateTime? at;
  ScanResult(this.kind, this.message, {this.studentName, this.bookingId, this.seatNo, this.at, this.txnId});
}

/// Account-based ticketing and fare collection. Every money movement runs in a
/// Firestore transaction and writes an append-only ledger entry whose id is its
/// idempotency key, so a fare is never charged twice (proposal §3.2, §3.4).
class FareService {
  static const _uuid = Uuid();
  static FieldValue get _now => FieldValue.serverTimestamp();
  static double _r2(double v) => (v * 100).roundToDouble() / 100;

  static String newQrToken() => _uuid.v4();
  static String qrPayload(Booking b) => 'FSQR|${b.id}|${b.qrToken ?? ''}';

  static Future<void> notify(String uid, String title, String body, {String link = ''}) =>
      Db.notifications.add({'uid': uid, 'title': title, 'body': body, 'link': link, 'read': false, 'createdAt': _now});

  static void _ledger(Transaction tx, String id, String uid, String type, double amount, String note, {String? bookingId}) {
    tx.set(Db.transactions.doc(id), {
      'uid': uid,
      'type': type,
      'amount': amount,
      'note': note,
      'bookingId': bookingId,
      'createdAt': _now,
    });
  }

  // ---------------------------------------------------------------- student
  /// Holds one seat on [route] at [departure] and reserves the fare in the wallet.
  static Future<Booking> holdSeat({required RouteInfo route, required DateTime departure, required AppUser student}) async {
    if (!route.active) throw AppError('This route is not running.');
    final cutoff = departure.subtract(Duration(minutes: route.cutoffMinutes));
    final tripRef = Db.trips.doc(Db.tripId(route.id, departure));
    final bookingRef = Db.bookings.doc('${tripRef.id}_${student.id}');
    final walletRef = Db.wallets.doc(student.id);

    await Db.fs.runTransaction((tx) async {
      final tripSnap = await tx.get(tripRef);
      final bookingSnap = await tx.get(bookingRef);
      final wallet = Wallet.from(await tx.get(walletRef));

      final Trip? trip = tripSnap.exists ? Trip.from(tripSnap) : null;
      final status = trip?.status ?? TripStatus.open;
      if (status == TripStatus.expired || status == TripStatus.completed || status == TripStatus.inProgress) {
        throw AppError('Booking for this departure has closed.');
      }
      if (status != TripStatus.confirmed && DateTime.now().isAfter(cutoff)) {
        throw AppError('Booking closed at the ${route.cutoffMinutes}-minute cutoff.');
      }
      if (bookingSnap.exists) {
        final b = Booking.from(bookingSnap);
        if (b.isActive || b.status == BookingStatus.boarded) throw AppError('You already have a seat on this trip.');
      }
      final fare = trip?.fare ?? route.fare;
      if (wallet.available < fare) throw InsufficientCredit(wallet.available, fare);

      final capacity = trip?.capacity ?? route.maxSeats;
      final taken = trip?.takenSeats ?? <int>[];
      if (taken.length >= capacity) throw AppError('This car is full.');
      final seat = List.generate(capacity, (i) => i + 1).firstWhere((s) => !taken.contains(s));
      final newCount = taken.length + 1;
      final minimum = trip?.minPassengers ?? route.minPassengers;

      String tripStatus = status;
      if (status == TripStatus.open && newCount >= minimum) tripStatus = TripStatus.ready;
      final bookingStatus = status == TripStatus.confirmed ? BookingStatus.confirmed : BookingStatus.held;

      if (trip == null) {
        tx.set(tripRef, {
          'routeId': route.id,
          'origin': route.origin,
          'destination': route.destination,
          'pickup': route.pickup,
          'dropoff': route.dropoff,
          'date': Db.dateKey(departure),
          'time': _hm(departure),
          'departureAt': Timestamp.fromDate(departure),
          'fare': route.fare,
          'commissionPct': route.commissionPct,
          'capacity': route.maxSeats,
          'minPassengers': route.minPassengers,
          'cutoffMinutes': route.cutoffMinutes,
          'qrSeconds': route.qrSeconds,
          'status': tripStatus,
          'takenSeats': [seat],
          'boardedCount': 0,
          'rejectedBy': <String>[],
          'driverId': null,
          'createdAt': _now,
        });
      } else {
        tx.update(tripRef, {'takenSeats': FieldValue.arrayUnion([seat]), 'status': tripStatus});
      }
      tx.set(bookingRef, {
        'tripId': tripRef.id,
        'studentId': student.id,
        'studentName': student.name,
        'status': bookingStatus,
        'origin': route.origin,
        'destination': route.destination,
        'time': _hm(departure),
        'departureAt': Timestamp.fromDate(departure),
        'fare': fare,
        'seatNo': seat,
        'qrToken': bookingStatus == BookingStatus.confirmed ? newQrToken() : null,
        'qrExpiresAt': bookingStatus == BookingStatus.confirmed ? Timestamp.fromDate(DateTime.now().add(Duration(seconds: route.qrSeconds))) : null,
        'createdAt': _now,
      });
      tx.set(walletRef, {'reserved': _r2(wallet.reserved + fare)}, SetOptions(merge: true));
      _ledger(tx, 'hold_${bookingRef.id}_${DateTime.now().millisecondsSinceEpoch}', student.id, TxnType.hold, fare,
          'Seat held · ${_hm(departure)} ${route.origin} → ${route.destination}',
          bookingId: bookingRef.id);
    });
    return Booking.from(await bookingRef.get());
  }

  /// Cancels a held or confirmed booking and releases the reserved fare.
  static Future<void> cancel(Booking booking) async {
    final bookingRef = Db.bookings.doc(booking.id);
    final tripRef = Db.trips.doc(booking.tripId);
    final walletRef = Db.wallets.doc(booking.studentId);
    await Db.fs.runTransaction((tx) async {
      final b = Booking.from(await tx.get(bookingRef));
      final trip = Trip.from(await tx.get(tripRef));
      final wallet = Wallet.from(await tx.get(walletRef));
      if (!b.isActive) throw AppError('This booking can no longer be cancelled.');
      final late = trip.status == TripStatus.confirmed && AppConfig.lateCancelFee > 0;
      final fee = late ? AppConfig.lateCancelFee : 0.0;
      final remaining = trip.booked - 1;
      var status = trip.status;
      if (status == TripStatus.ready && remaining < trip.minPassengers) status = TripStatus.open;

      tx.update(bookingRef, {'status': BookingStatus.cancelled, 'qrToken': null, 'cancelledAt': _now});
      tx.update(tripRef, {'takenSeats': FieldValue.arrayRemove([b.seatNo]), 'status': status});
      tx.set(walletRef, {'reserved': _r2(max(0, wallet.reserved - b.fare)), 'balance': _r2(wallet.balance - fee)}, SetOptions(merge: true));
      _ledger(tx, 'release_${b.id}_${DateTime.now().millisecondsSinceEpoch}', b.studentId, TxnType.release, b.fare, 'Cancelled · ${b.time} ${b.route}', bookingId: b.id);
      if (fee > 0) _ledger(tx, 'fee_${b.id}', b.studentId, TxnType.fee, fee, 'Late cancellation fee', bookingId: b.id);
    });
  }

  /// Releases the hold on a booking that will not run (expired trip, no-show policy, driver cancelled).
  static Future<void> release(String bookingId, {required String newStatus, required String reason}) async {
    final bookingRef = Db.bookings.doc(bookingId);
    await Db.fs.runTransaction((tx) async {
      final snap = await tx.get(bookingRef);
      if (!snap.exists) return;
      final b = Booking.from(snap);
      if (!b.isActive) return; // already settled, nothing to do (idempotent)
      final walletRef = Db.wallets.doc(b.studentId);
      final wallet = Wallet.from(await tx.get(walletRef));
      tx.update(bookingRef, {'status': newStatus, 'qrToken': null});
      tx.set(walletRef, {'reserved': _r2(max(0, wallet.reserved - b.fare))}, SetOptions(merge: true));
      _ledger(tx, 'release_${b.id}', b.studentId, TxnType.release, b.fare, '$reason · ${b.time} ${b.route}', bookingId: b.id);
    });
  }

  /// Expires trips that passed their cutoff without enough students or a driver,
  /// and releases every hold on them (proposal §5.1).
  static Future<int> expireOverdueTrips() async {
    var expired = 0;
    for (final status in [TripStatus.open, TripStatus.ready]) {
      final snap = await Db.trips.where('status', isEqualTo: status).get();
      for (final doc in snap.docs) {
        final trip = Trip.from(doc);
        if (DateTime.now().isBefore(trip.cutoffAt)) continue;
        await doc.reference.update({'status': TripStatus.expired});
        expired++;
        final reason = trip.booked < trip.minPassengers ? 'Fewer than ${students(trip.minPassengers)}' : 'No driver available';
        final bookings = await Db.bookings.where('tripId', isEqualTo: trip.id).get();
        for (final b in bookings.docs.map(Booking.from).where((b) => b.isActive)) {
          await release(b.id, newStatus: BookingStatus.released, reason: reason);
          await notify(b.studentId, '${trip.time} trip didn’t run', '$reason. ${rm(b.fare)} was released to your wallet.', link: 'wallet');
        }
      }
    }
    return expired;
  }

  /// Issues a fresh single-use QR token for a confirmed booking.
  static Future<void> refreshQr(Booking b, int seconds) => Db.bookings.doc(b.id).update({
        'qrToken': newQrToken(),
        'qrExpiresAt': Timestamp.fromDate(DateTime.now().add(Duration(seconds: seconds))),
      });

  static Future<void> topUp(String uid, double amount) async {
    if (amount < 6 || amount > 200) throw AppError('Top up between RM6 and RM200.');
    final walletRef = Db.wallets.doc(uid);
    await Db.fs.runTransaction((tx) async {
      final w = Wallet.from(await tx.get(walletRef));
      tx.set(walletRef, {'balance': _r2(w.balance + amount), 'reserved': w.reserved}, SetOptions(merge: true));
      _ledger(tx, 'topup_${uid}_${DateTime.now().millisecondsSinceEpoch}', uid, TxnType.topup, amount, 'Top-up (simulated)');
    });
  }

  // ---------------------------------------------------------------- driver
  static Future<void> accept(Trip t, AppUser driver, Vehicle vehicle) async {
    final tripRef = Db.trips.doc(t.id);
    await Db.fs.runTransaction((tx) async {
      final trip = Trip.from(await tx.get(tripRef));
      if (trip.hasDriver) throw AppError('Another driver already accepted this trip.');
      if (trip.status != TripStatus.ready) throw AppError('This trip is no longer waiting for a driver.');
      if (trip.booked > vehicle.capacity) throw AppError('Your car has fewer seats than this trip needs.');
      tx.update(tripRef, {
        'driverId': driver.id,
        'driverName': driver.name,
        'plate': vehicle.plate,
        'vehicleModel': vehicle.model,
        'vehicleId': vehicle.id,
        'capacity': min(trip.capacity, vehicle.capacity),
        'status': TripStatus.confirmed,
        'acceptedAt': _now,
      });
    });
    final held = await Db.bookings.where('tripId', isEqualTo: t.id).get();
    final batch = Db.fs.batch();
    final qrSeconds = (await Db.routes.doc(t.routeId).get()).data()?['qrSeconds'] ?? 60;
    final students = <String>[];
    for (final d in held.docs) {
      final b = Booking.from(d);
      if (b.status != BookingStatus.held) continue;
      students.add(b.studentId);
      batch.update(d.reference, {
        'status': BookingStatus.confirmed,
        'qrToken': newQrToken(),
        'qrExpiresAt': Timestamp.fromDate(DateTime.now().add(Duration(seconds: (qrSeconds as num).toInt()))),
      });
    }
    await batch.commit();
    for (final s in students) {
      await notify(s, 'Your ${t.time} trip is confirmed', '${driver.name} (${vehicle.plate}) accepted. Your QR pass is ready.', link: 'pass');
    }
  }

  static Future<void> reject(Trip t, String driverId) => Db.trips.doc(t.id).update({'rejectedBy': FieldValue.arrayUnion([driverId])});

  static Future<void> start(Trip t) async {
    if (t.status != TripStatus.confirmed) throw AppError('Only a confirmed trip can start.');
    if (t.boardedCount == 0) throw AppError('Scan at least one passenger before starting.');
    await Db.trips.doc(t.id).update({'status': TripStatus.inProgress, 'startedAt': _now});
  }

  static Future<void> reportDelay(Trip t, int minutes) async {
    await Db.trips.doc(t.id).update({'delayMinutes': minutes});
    final bookings = await Db.bookings.where('tripId', isEqualTo: t.id).get();
    for (final b in bookings.docs.map(Booking.from).where((b) => b.isActive)) {
      await notify(b.studentId, '${t.time} trip delayed', 'Your driver is running about $minutes minutes late.', link: 'pass');
    }
  }

  /// Completes the trip, creates its settlement record and handles no-shows.
  static Future<Payout> complete(Trip t) async {
    final tripRef = Db.trips.doc(t.id);
    final payoutRef = Db.payouts.doc(t.id);
    await Db.fs.runTransaction((tx) async {
      final trip = Trip.from(await tx.get(tripRef));
      final existing = await tx.get(payoutRef);
      if (trip.status == TripStatus.completed && existing.exists) return; // idempotent
      if (trip.status != TripStatus.inProgress && trip.status != TripStatus.confirmed) {
        throw AppError('This trip cannot be completed.');
      }
      final gross = _r2(trip.boardedCount * trip.fare);
      final driverShare = _r2(gross * (100 - trip.commissionPct) / 100);
      tx.update(tripRef, {'status': TripStatus.completed, 'completedAt': _now});
      tx.set(payoutRef, {
        'tripId': trip.id,
        'driverId': trip.driverId,
        'label': '${trip.time} ${trip.origin} → ${trip.destination}',
        'date': trip.date,
        'boardings': trip.boardedCount,
        'gross': gross,
        'driverShare': driverShare,
        'platformShare': _r2(gross - driverShare),
        'status': 'pending',
        'createdAt': _now,
      });
    });
    final bookings = await Db.bookings.where('tripId', isEqualTo: t.id).get();
    for (final b in bookings.docs.map(Booking.from).where((b) => b.status == BookingStatus.confirmed)) {
      await release(b.id, newStatus: BookingStatus.noShow, reason: 'No-show (no fee under current policy)');
      await notify(b.studentId, 'Marked as no-show', 'You weren’t scanned on the ${t.time} trip. Your ${rm(b.fare)} hold was released.', link: 'wallet');
    }
    return Payout.from(await payoutRef.get());
  }

  /// Validates a scanned QR and posts the fare deduction and boarding record in
  /// one transaction. A repeat scan returns the earlier result and charges nothing.
  static Future<ScanResult> scan({required Trip trip, required String payload, required String driverId}) async {
    final parts = payload.split('|');
    if (parts.length != 3 || parts[0] != 'FSQR') {
      return _refused(trip, driverId, payload, ScanResult(ScanKind.invalid, 'This is not a Feeder Shuttle pass.'));
    }
    final bookingId = parts[1], token = parts[2];
    final boardingRef = Db.boardings.doc(bookingId);
    final bookingRef = Db.bookings.doc(bookingId);
    final tripRef = Db.trips.doc(trip.id);

    final result = await Db.fs.runTransaction<ScanResult>((tx) async {
      final boardingSnap = await tx.get(boardingRef);
      final bookingSnap = await tx.get(bookingRef);
      if (boardingSnap.exists) {
        final m = boardingSnap.data()!;
        return ScanResult(ScanKind.duplicate, 'Already boarded. No second charge.',
            studentName: m['studentName'], seatNo: (m['seatNo'] as num?)?.toInt(), bookingId: bookingId,
            at: (m['scannedAt'] as Timestamp?)?.toDate(), txnId: 'fare_$bookingId');
      }
      if (!bookingSnap.exists) return ScanResult(ScanKind.invalid, 'No booking found for this pass.');
      final b = Booking.from(bookingSnap);
      if (b.tripId != trip.id) {
        return ScanResult(ScanKind.wrongTrip, 'Booked on the ${b.time} ${b.route} trip.', studentName: b.studentName, bookingId: b.id);
      }
      if (b.status != BookingStatus.confirmed) {
        return ScanResult(ScanKind.invalid, 'This booking is ${b.status}.', studentName: b.studentName, bookingId: b.id);
      }
      final expiry = b.qrExpiresAt?.add(const Duration(seconds: AppConfig.qrGraceSeconds));
      if (token != b.qrToken || expiry == null || DateTime.now().isAfter(expiry)) {
        return ScanResult(ScanKind.expired, 'Code expired. Ask the student to reopen their pass.', studentName: b.studentName, bookingId: b.id);
      }
      final t = Trip.from(await tx.get(tripRef));
      if (t.status != TripStatus.confirmed && t.status != TripStatus.inProgress) {
        return ScanResult(ScanKind.invalid, 'This trip is not open for boarding.');
      }
      if (t.boardedCount >= t.capacity) return ScanResult(ScanKind.full, 'All ${t.capacity} seats have already boarded.');

      final walletRef = Db.wallets.doc(b.studentId);
      final w = Wallet.from(await tx.get(walletRef));
      tx.set(boardingRef, {
        'bookingId': b.id,
        'tripId': t.id,
        'studentId': b.studentId,
        'studentName': b.studentName,
        'seatNo': b.seatNo,
        'driverId': driverId,
        'fare': b.fare,
        'scannedAt': _now,
        'status': 'approved',
      });
      tx.update(bookingRef, {'status': BookingStatus.boarded, 'boardedAt': _now, 'qrToken': null});
      tx.set(walletRef, {'balance': _r2(w.balance - b.fare), 'reserved': _r2(max(0, w.reserved - b.fare))}, SetOptions(merge: true));
      _ledger(tx, 'fare_${b.id}', b.studentId, TxnType.fare, b.fare, 'Fare · ${b.time} ${b.route}', bookingId: b.id);
      tx.update(tripRef, {'boardedCount': FieldValue.increment(1)});
      return ScanResult(ScanKind.accepted, '${rm(b.fare)} fare recorded', studentName: b.studentName, seatNo: b.seatNo, bookingId: b.id, at: DateTime.now(), txnId: 'fare_${b.id}');
    });
    if (result.kind != ScanKind.accepted && result.kind != ScanKind.duplicate) {
      return _refused(trip, driverId, payload, result);
    }
    return result;
  }

  static Future<ScanResult> _refused(Trip trip, String driverId, String payload, ScanResult r) async {
    await Db.scanAttempts.add({'tripId': trip.id, 'driverId': driverId, 'result': r.kind.name, 'bookingId': r.bookingId, 'createdAt': _now});
    return r;
  }

  // ---------------------------------------------------------------- admin
  static Future<void> approveRefund(Incident i) async {
    if (i.bookingId == null) throw AppError('This report is not linked to a booking.');
    final bookingRef = Db.bookings.doc(i.bookingId);
    final fareRef = Db.transactions.doc('fare_${i.bookingId}');
    final refundRef = Db.transactions.doc('refund_${i.bookingId}');
    await Db.fs.runTransaction((tx) async {
      final b = Booking.from(await tx.get(bookingRef));
      final fare = await tx.get(fareRef);
      final refund = await tx.get(refundRef);
      if (!fare.exists) throw AppError('No fare was charged for this booking.');
      if (refund.exists) throw AppError('This booking was already refunded.');
      final walletRef = Db.wallets.doc(b.studentId);
      final w = Wallet.from(await tx.get(walletRef));
      tx.set(walletRef, {'balance': _r2(w.balance + b.fare)}, SetOptions(merge: true));
      _ledger(tx, refundRef.id, b.studentId, TxnType.refund, b.fare, 'Refund approved · ${b.time} ${b.route}', bookingId: b.id);
      tx.update(Db.incidents.doc(i.id), {'status': 'resolved', 'resolution': 'refunded', 'resolvedAt': _now});
    });
    await notify(i.reporterId, 'Refund approved', 'The fare for your ${i.tripLabel ?? 'trip'} is back in your wallet.', link: 'wallet');
  }

  static Future<void> declineIncident(Incident i, String reason) async {
    await Db.incidents.doc(i.id).update({'status': 'resolved', 'resolution': 'declined', 'note': reason, 'resolvedAt': _now});
    await notify(i.reporterId, 'Report reviewed', reason.isEmpty ? 'Facilities Management reviewed your report.' : reason);
  }

  static Future<void> settlePayout(Payout p) => Db.payouts.doc(p.id).update({'status': 'settled', 'settledAt': _now});

  static String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
