import 'package:flutter/material.dart';

import '../../config.dart';
import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';
import 'notifications.dart';
import 'report_issue.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    _reload();
  }

  /// The verified flag is cached at sign-in; ask Firebase for the latest value.
  Future<void> _reload() async {
    await AccountService.auth.currentUser?.reload();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    final verified = AccountService.auth.currentUser?.emailVerified ?? false;
    return Scaffold(
      appBar: AppBar(title: Text('Profile', style: display(22)), automaticallyImplyLeading: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Initials(user.name, size: 56, bg: C.amber, fg: C.navy),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                Text('Student ID ${user.studentId}', style: const TextStyle(color: C.onNavyMuted, fontSize: 13)),
                const SizedBox(height: 6),
                Pill(verified ? 'UniKL verified' : 'Email not verified', verified ? Tone.ok : Tone.warn),
              ]),
            ),
          ]),
        ),
        if (!verified) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton(
              onPressed: () => guard(context, () => AccountService.auth.currentUser!.sendEmailVerification(),
                  success: 'Sent. Check Junk or Quarantine if it isn’t in your inbox.'),
              child: const Text('Resend email'),
            ),
            TextButton(onPressed: _reload, child: const Text('I’ve verified')),
          ]),
        ],
        const SizedBox(height: 12),
        StreamBuilder<List<Booking>>(
          stream: Db.studentBookings(user.id),
          builder: (context, s) {
            final b = s.data ?? [];
            final boarded = b.where((x) => x.status == BookingStatus.boarded);
            final total = boarded.fold<double>(0, (a, x) => a + x.fare);
            return Row(children: [
              Expanded(child: Stat('Trips taken', '${boarded.length}')),
              const SizedBox(width: 8),
              Expanded(child: Stat('Total fares', rm(total).replaceAll('.00', ''))),
              const SizedBox(width: 8),
              Expanded(child: Stat('No-shows', '${b.where((x) => x.status == BookingStatus.noShow).length}')),
            ]);
          },
        ),
        const SizedBox(height: 16),
        const CapsLabel('Account'),
        _Group([
          _Row('Personal details', () => _info(context, 'Personal details', 'Name: ${user.name}\nStudent ID: ${user.studentId}\nEmail: ${user.email}')),
          _Row('Change password', () => guard(context, () => AccountService.resetPassword(user.email), success: 'Password reset link sent to ${user.email}.')),
          _Row('Notifications', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
        ]),
        const SizedBox(height: 16),
        const CapsLabel('Help & safety'),
        _Group([
          _Row('Report a problem or safety issue', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportIssueScreen()))),
          _Row('Emergency contact', () => _info(context, 'Emergency contact', 'Police / ambulance: 999\nUniKL MIIT security: [CAMPUS SECURITY NUMBER]\n\nUse "Report a problem" for anything that is not urgent.')),
          _Row('Fare & cancellation policy', () => _info(context, 'Fare & cancellation policy',
              '• RM6 per person per one-way trip.\n• Your fare is held when you book and charged only when the driver scans your QR.\n• A trip runs once 3 students book and a driver accepts. Otherwise your hold is released at the cutoff.\n• Cancelling is free until the cutoff. Late-cancellation fee after a driver accepts: ${rm(AppConfig.lateCancelFee)} (policy to be confirmed).\n• No-shows are logged. No fee under the current policy.')),
        ]),
        const SizedBox(height: 16),
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: C.badFg),
          onPressed: AccountService.signOut,
          child: const Text('Sign out'),
        ),
      ]),
    );
  }

  static void _info(BuildContext context, String title, String body) => showDialog(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body, style: const TextStyle(height: 1.5)),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close'))],
        ),
      );
}

class _Group extends StatelessWidget {
  final List<Widget> rows;
  const _Group(this.rows);
  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16), r],
        ]),
      );
}

class _Row extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Row(this.label, this.onTap);
  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(label, style: const TextStyle(fontSize: 14)),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF9AA8B6)),
        onTap: onTap,
      );
}
