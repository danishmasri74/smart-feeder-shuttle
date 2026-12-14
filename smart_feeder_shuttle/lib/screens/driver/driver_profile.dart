import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';
import '../student/notifications.dart';
import '../student/report_issue.dart';
import 'driver_shell.dart';

/// Driver profile and vehicle. Also the whole app for a driver whose
/// application is still pending or was rejected.
class DriverProfileScreen extends StatelessWidget {
  const DriverProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    final (statusLabel, tone) = switch (user.status) {
      'active' => ('Approved driver', Tone.ok),
      'pending' => ('Application under review', Tone.warn),
      'rejected' => ('Needs changes', Tone.bad),
      'suspended' => ('Suspended', Tone.bad),
      _ => (user.status, Tone.neutral),
    };
    return Scaffold(
      backgroundColor: C.driverDark,
      body: SafeArea(
        child: StreamBuilder<Vehicle?>(
          stream: Db.vehicle(user.vehicleId),
          builder: (context, s) {
            final v = s.data;
            return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
              Text('Profile', style: display(24, color: Colors.white)),
              const SizedBox(height: 16),
              DarkCard(
                child: Row(children: [
                  Initials(user.name, size: 56, bg: C.amber, fg: C.navy),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(user.name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(user.phone.isEmpty ? user.email : '${user.phone} · ${user.email}', style: darkMuted),
                      const SizedBox(height: 6),
                      Pill(statusLabel, tone),
                    ]),
                  ),
                ]),
              ),
              if (user.status == 'pending') ...[
                const SizedBox(height: 12),
                const Note(
                  'Facilities Management is checking your documents. Bring the originals to the UniKL MIIT office. You’ll get a notification once you’re approved.',
                  tone: Tone.warn,
                  icon: Icons.hourglass_top,
                ),
              ],
              if (user.status == 'rejected' || user.status == 'suspended') ...[
                const SizedBox(height: 12),
                const Note('Your account can’t take trips right now. Check your notifications for what to fix, or contact Facilities Management.',
                    tone: Tone.bad, icon: Icons.error_outline),
              ],
              const SizedBox(height: 16),
              const Text('Vehicle', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DarkCard(
                child: v == null
                    ? const Text('No vehicle on file.', style: darkMuted)
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(v.plate, style: display(22, color: Colors.white)),
                              Text('${v.model} · ${v.capacity} passenger seats', style: darkMuted),
                            ]),
                          ),
                          Pill(v.permitStatus == 'approved' ? 'Permit OK' : 'Permit ${v.permitStatus}', v.permitStatus == 'approved' ? Tone.ok : Tone.warn),
                        ]),
                        const Divider(color: Color(0xFF2C3E54), height: 24),
                        for (final e in v.documents.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(children: [
                              Icon(e.value ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: e.value ? C.amber : C.onDarkMuted),
                              const SizedBox(width: 10),
                              Expanded(child: Text(e.key, style: const TextStyle(color: Colors.white, fontSize: 14))),
                              Text(e.value ? 'Verified' : 'Pending', style: darkMuted),
                            ]),
                          ),
                      ]),
              ),
              const SizedBox(height: 16),
              DarkCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  _row(context, Icons.notifications_none, 'Notifications', const NotificationsScreen()),
                  const Divider(color: Color(0xFF2C3E54), height: 1),
                  _row(context, Icons.report_outlined, 'Report a problem or safety issue', const ReportIssueScreen()),
                ]),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(backgroundColor: Colors.transparent, foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF3D536C))),
                onPressed: AccountService.signOut,
                child: const Text('Sign out'),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, Widget page) => ListTile(
        leading: Icon(icon, color: C.onDarkMuted),
        title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
        trailing: const Icon(Icons.chevron_right, color: C.onDarkMuted),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      );
}
