import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../config.dart';
import '../models.dart';
import '../theme.dart' show AppError;
import 'db.dart';
import 'fare_service.dart';

/// Sign-in, registration, profiles, driver approval, routes and reports.
class AccountService {
  static final auth = FirebaseAuth.instance;
  static FieldValue get _now => FieldValue.serverTimestamp();

  static String _authMessage(FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'Email or password is incorrect.',
        'email-already-in-use' => 'An account with this email already exists.',
        'weak-password' => 'Use at least 8 characters for your password.',
        'invalid-email' => 'That email address is not valid.',
        'network-request-failed' => 'No internet connection.',
        _ => e.message ?? 'Sign-in failed (${e.code}).',
      };

  /// Staff and demo logins have a username instead of a real email. A username
  /// maps to `<username>@feeder-shuttle.test`; `.test` can never receive mail,
  /// so nobody outside can request a password reset for these accounts.
  static const usernameDomain = 'feeder-shuttle.test';
  static String loginEmail(String input) {
    final s = input.trim().toLowerCase();
    return s.contains('@') ? s : '$s@$usernameDomain';
  }

  static Future<void> signIn(String email, String password) async {
    try {
      await auth.signInWithEmailAndPassword(email: loginEmail(email), password: password);
    } on FirebaseAuthException catch (e) {
      throw AppError(_authMessage(e));
    }
  }

  static Future<void> signOut() => auth.signOut();

  static Future<void> resetPassword(String email) async {
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AppError(_authMessage(e));
    }
  }

  static Future<UserCredential> _create(String email, String password) async {
    if (password.length < 8) throw AppError('Use at least 8 characters for your password.');
    try {
      return await auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw AppError(_authMessage(e));
    }
  }

  static Future<void> registerStudent({required String name, required String studentId, required String email, required String password}) async {
    if (!email.trim().toLowerCase().endsWith('@${AppConfig.studentEmailDomain}')) {
      throw AppError('Use your UniKL student email (@${AppConfig.studentEmailDomain}).');
    }
    if (!RegExp(r'^\d{8,12}$').hasMatch(studentId.trim())) throw AppError('Student ID should be 8–12 digits.');
    final cred = await _create(email, password);
    final uid = cred.user!.uid;
    final batch = Db.fs.batch();
    batch.set(Db.users.doc(uid), {
      'role': Role.student.name,
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'studentId': studentId.trim(),
      'status': 'active',
      'createdAt': _now,
    });
    batch.set(Db.wallets.doc(uid), {'balance': 0.0, 'reserved': 0.0});
    await batch.commit();
    await cred.user!.sendEmailVerification();
  }

  static Future<void> registerDriver({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String carModel,
    required String plate,
    required int seats,
  }) async {
    if (seats < 1 || seats > 4) throw AppError('Passenger seats must be between 1 and 4 (5-seat car).');
    final cred = await _create(email, password);
    final uid = cred.user!.uid;
    final vehicleRef = Db.vehicles.doc();
    final batch = Db.fs.batch();
    batch.set(vehicleRef, {
      'ownerId': uid,
      'model': carModel.trim(),
      'plate': plate.trim().toUpperCase(),
      'capacity': seats,
      'permitStatus': 'pending',
      'documents': {'Driving licence': false, 'E-hailing (EVP) permit': false, 'Vehicle insurance': false, 'Road tax & car photos': false},
      'createdAt': _now,
    });
    batch.set(Db.users.doc(uid), {
      'role': Role.driver.name,
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone.trim(),
      'status': 'pending',
      'available': false,
      'vehicleId': vehicleRef.id,
      'createdAt': _now,
    });
    await batch.commit();
  }

  static bool get emailVerifiedOk => !AppConfig.requireEmailVerification || (auth.currentUser?.emailVerified ?? false);

  static Future<void> setAvailable(String uid, bool v) => Db.users.doc(uid).update({'available': v});

  static Future<void> markAllRead(String uid) async {
    final snap = await Db.notifications.where('uid', isEqualTo: uid).where('read', isEqualTo: false).get();
    final batch = Db.fs.batch();
    for (final d in snap.docs) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();
  }

  static Future<void> reportIncident({required AppUser reporter, required String category, required String description, Booking? booking}) async {
    if (description.trim().length < 5) throw AppError('Tell us a little more about what happened.');
    await Db.incidents.add({
      'reporterId': reporter.id,
      'reporterName': reporter.name,
      'reporterRole': reporter.role.name,
      'category': category,
      'description': description.trim(),
      'tripId': booking?.tripId,
      'bookingId': booking?.id,
      'tripLabel': booking == null ? null : '${booking.time} ${booking.route}',
      'status': 'open',
      'createdAt': _now,
    });
  }

  // ---------------------------------------------------------------- admin
  static Future<void> setDocumentChecked(Vehicle v, String doc, bool value) =>
      Db.vehicles.doc(v.id).update({'documents.$doc': value});

  static Future<void> decideDriver(AppUser driver, Vehicle? v, {required bool approve, String note = ''}) async {
    if (approve && v != null && v.documents.values.any((ok) => !ok)) {
      throw AppError('Tick every document before approving.');
    }
    if (!approve && note.trim().isEmpty) throw AppError('Add a note so the driver knows what to fix.');
    final batch = Db.fs.batch();
    batch.update(Db.users.doc(driver.id), {'status': approve ? 'active' : 'rejected', 'reviewNote': note.trim()});
    if (v != null) batch.update(Db.vehicles.doc(v.id), {'permitStatus': approve ? 'approved' : 'rejected'});
    await batch.commit();
    await FareService.notify(driver.id, approve ? 'You’re approved to drive' : 'Application needs changes',
        approve ? 'Switch on availability to start getting trip requests.' : note.trim());
  }

  static Future<void> setUserStatus(AppUser u, String status) => Db.users.doc(u.id).update({'status': status});

  /// Gives an existing account admin rights (or takes them away).
  static Future<void> setRole(AppUser u, Role role) async {
    if (u.id == auth.currentUser?.uid) throw AppError('You can’t change your own role.');
    await Db.users.doc(u.id).update({'role': role.name, 'status': 'active'});
    await FareService.notify(u.id, role == Role.admin ? 'You’re now an admin' : 'Admin access removed',
        role == Role.admin ? 'The app now opens the Facilities Management screens.' : 'Your account is back to a student account.');
  }

  /// Creates a brand-new admin login. A second Firebase app instance is used so
  /// the admin doing this stays signed in. The new admin should change the
  /// temporary password with "Forgot password?" on first sign-in.
  static Future<void> createAdmin({required String name, required String email, required String tempPassword}) async {
    if (name.trim().isEmpty) throw AppError('Enter the new admin’s name.');
    if (tempPassword.length < 8) throw AppError('The temporary password needs at least 8 characters.');
    final secondary = Firebase.apps.where((a) => a.name == 'admin-create').firstOrNull ??
        await Firebase.initializeApp(name: 'admin-create', options: Firebase.app().options);
    final otherAuth = FirebaseAuth.instanceFor(app: secondary);
    UserCredential cred;
    try {
      cred = await otherAuth.createUserWithEmailAndPassword(email: email.trim(), password: tempPassword);
    } on FirebaseAuthException catch (e) {
      throw AppError(_authMessage(e));
    }
    try {
      // Written with the signed-in admin's session, which the rules allow.
      await Db.users.doc(cred.user!.uid).set({
        'role': Role.admin.name,
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'status': 'active',
        'createdBy': auth.currentUser?.uid,
        'createdAt': _now,
      });
    } finally {
      await otherAuth.signOut();
    }
  }

  static Future<void> updateRoute(RouteInfo r, Map<String, dynamic> fields) async {
    final fare = (fields['fare'] as num?)?.toDouble() ?? r.fare;
    final minP = (fields['minPassengers'] as num?)?.toInt() ?? r.minPassengers;
    final maxS = (fields['maxSeats'] as num?)?.toInt() ?? r.maxSeats;
    if (fare <= 0) throw AppError('Fare must be more than RM0.');
    if (maxS < 1 || maxS > 4) throw AppError('A 5-seat car carries at most 4 passengers.');
    if (minP < 1 || minP > maxS) throw AppError('Minimum students must be between 1 and the seat count.');
    await Db.routes.doc(r.id).update({...fields, 'updatedAt': _now});
  }

  /// Creates the pilot and expansion routes from proposal §2.2 if none exist.
  static Future<void> seedRoutes() async {
    final existing = await Db.routes.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final common = {'fare': 6.0, 'commissionPct': 15.0, 'minPassengers': 3, 'maxSeats': 4, 'cutoffMinutes': 15, 'qrSeconds': 60};
    final batch = Db.fs.batch();
    batch.set(Db.routes.doc('tandok_lrt'), {
      ...common,
      'name': 'Jalan Tandok Hostel → Bank Rakyat–Bangsar LRT',
      'shortLabel': 'To Bangsar LRT',
      'origin': 'Jalan Tandok Hostel',
      'destination': 'Bangsar LRT',
      'pickup': 'Gate A',
      'dropoff': 'Bank Rakyat–Bangsar LRT',
      'departureTimes': ['07:00', '07:30', '08:00', '08:30', '12:30'],
      'active': true,
      'sort': 1,
    });
    batch.set(Db.routes.doc('lrt_tandok'), {
      ...common,
      'name': 'Bank Rakyat–Bangsar LRT → Jalan Tandok Hostel',
      'shortLabel': 'To Tandok Hostel',
      'origin': 'Bangsar LRT',
      'destination': 'Jalan Tandok Hostel',
      'pickup': 'Exit B pickup bay',
      'dropoff': 'Gate A',
      'departureTimes': ['09:00', '13:30', '17:30', '18:00', '19:00'],
      'active': true,
      'sort': 2,
    });
    batch.set(Db.routes.doc('pantai_kerinchi'), {
      ...common,
      'name': 'Jalan Pantai Endah Hostel → Kerinchi LRT',
      'shortLabel': 'To Kerinchi LRT',
      'origin': 'Jalan Pantai Endah Hostel',
      'destination': 'Kerinchi LRT',
      'pickup': 'Main gate',
      'dropoff': 'Kerinchi LRT',
      'departureTimes': ['07:30', '08:00'],
      'active': false,
      'sort': 3,
    });
    batch.set(Db.routes.doc('kerinchi_pantai'), {
      ...common,
      'name': 'Kerinchi LRT → Jalan Pantai Endah Hostel',
      'shortLabel': 'To Pantai Endah',
      'origin': 'Kerinchi LRT',
      'destination': 'Jalan Pantai Endah Hostel',
      'pickup': 'Kerinchi LRT',
      'dropoff': 'Main gate',
      'departureTimes': ['17:30', '18:00'],
      'active': false,
      'sort': 4,
    });
    await batch.commit();
  }
}
