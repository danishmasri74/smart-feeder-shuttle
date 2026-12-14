import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';
import 'student_shell.dart';

/// Shared by every role. Links jump to a student tab where it makes sense.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [TextButton(onPressed: () => AccountService.markAllRead(user.id), child: const Text('Mark all read'))],
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: Db.userNotifications(user.id),
        builder: (context, s) {
          final all = s.data ?? [];
          if (s.hasData && all.isEmpty) return const EmptyState('No notifications yet.');
          final today = DateTime.now();
          bool isToday(DateTime d) => d.year == today.year && d.month == today.month && d.day == today.day;
          final t = all.where((n) => isToday(n.createdAt)).toList();
          final e = all.where((n) => !isToday(n.createdAt)).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            if (t.isNotEmpty) const CapsLabel('Today'),
            for (final n in t) _Item(n),
            if (e.isNotEmpty) const CapsLabel('Earlier'),
            for (final n in e) _Item(n),
          ]);
        },
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final AppNotification n;
  const _Item(this.n);
  @override
  Widget build(BuildContext context) {
    final lower = n.title.toLowerCase();
    final tone = lower.contains('confirmed') || lower.contains('approved') || lower.contains('added')
        ? Tone.ok
        : (lower.contains('need') || lower.contains('delay') || lower.contains('didn') ? Tone.warn : Tone.info);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        color: n.read ? const Color(0xFFF9FAFB) : Colors.white,
        padding: const EdgeInsets.all(14),
        onTap: () {
          Db.notifications.doc(n.id).update({'read': true});
          final shell = StudentShell.of(context);
          if (shell == null) return;
          if (n.link == 'wallet') shell.go(StudentShellState.wallet);
          if (n.link == 'pass') shell.go(StudentShellState.trips);
        },
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(tone == Tone.ok ? Icons.check : (tone == Tone.warn ? Icons.priority_high : Icons.info_outline), size: 18, color: tone.fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(n.body, style: const TextStyle(fontSize: 13, height: 1.45, color: C.muted)),
              const SizedBox(height: 3),
              Text(DateFormat('d MMM, HH:mm').format(n.createdAt), style: const TextStyle(fontSize: 11, color: C.muted)),
            ]),
          ),
          if (!n.read)
            Semantics(label: 'Unread', child: Container(width: 9, height: 9, margin: const EdgeInsets.only(top: 6), decoration: const BoxDecoration(color: C.link, shape: BoxShape.circle))),
        ]),
      ),
    );
  }
}
