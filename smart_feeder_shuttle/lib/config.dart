/// App-wide switches for the coursework prototype.
class AppConfig {
  /// Only addresses on this domain can register as students.
  static const studentEmailDomain = 's.unikl.edu.my';

  /// Real UniKL verification needs a real inbox. Turn this on to require the
  /// emailed verification link before a student can book.
  static const requireEmailVerification = false;

  /// Late-cancellation fee after a driver accepts. The proposal says this policy
  /// still needs stakeholder validation, so it is 0 for now.
  static const lateCancelFee = 0.0;

  /// Processing allowance used in finance reports (proposal §6.1).
  static const processingPct = 2.0;

  /// Fixed monthly overhead used in finance reports (proposal §6.1).
  static const monthlyOverhead = 250.0;
  static const operatingDaysPerMonth = 22;
  static const dailyTripTarget = 10;

  /// Grace period for a QR code that expired while being scanned.
  static const qrGraceSeconds = 10;
}
