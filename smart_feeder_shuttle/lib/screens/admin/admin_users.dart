import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';
import 'admin_approval.dart';

class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key});

  static (String, Tone) statusOf(AppUser u) => switch (u.status) {
        'active' => ('Active', Tone.ok),
        'pending' => ('Pending review', Tone.warn),
        'rejected' => ('Needs changes', Tone.bad),
        'suspended' => ('Suspended', Tone.bad),
        _ => (u.status, Tone.neutral),
      };

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text('Users', style: display(22)),
            bottom: const TabBar(tabs: [Tab(text: 'Drivers'), Tab(text: 'Students'), Tab(text: 'Admins')]),
          ),
          body: const TabBarView(children: [_List(role: Role.driver), _List(role: Role.student), _List(role: Role.admin)]),
        ),
      );
}

class _List extends StatefulWidget {
  final Role role;
  const _List({required this.role});
  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  String _q = '';
  @override
  Widget build(BuildContext context) => StreamBuilder<List<AppUser>>(
        stream: Db.usersWithRole(widget.role),
        builder: (context, s) {
          var list = s.data ?? [];
          if (_q.isNotEmpty) {
            list = list.where((u) => '${u.name} ${u.email} ${u.studentId}'.toLowerCase().contains(_q)).toList();
          }
          // Pending driver applications go first.
          list.sort((a, b) => (a.status == 'pending' ? 0 : 1).compareTo(b.status == 'pending' ? 0 : 1));
          return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
            TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, email or ID'),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),
            if (widget.role == Role.admin) ...[
              FilledButton.icon(
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  backgroundColor: Colors.white,
                  builder: (_) => const _AddAdminSheet(),
                ),
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Add admin'),
              ),
              const SizedBox(height: 6),
              const Text('To give an existing student admin rights, open them in the Students tab.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(height: 12),
            ],
            if (s.hasData && list.isEmpty) const EmptyState('No users found.'),
            for (final u in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: () => switch (widget.role) {
                    Role.driver => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminApprovalScreen(driver: u))),
                    Role.student => _studentActions(context, u),
                    Role.admin => _adminActions(context, u),
                  },
                  child: Row(children: [
                    Initials(u.name, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(widget.role == Role.student ? '${u.studentId} · ${u.email}' : (u.phone.isEmpty ? u.email : u.phone),
                            style: const TextStyle(fontSize: 12, color: C.muted), overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    Pill(AdminUsersScreen.statusOf(u).$1, AdminUsersScreen.statusOf(u).$2),
                  ]),
                ),
              ),
          ]);
        },
      );

  Future<void> _studentActions(BuildContext context, AppUser u) => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        backgroundColor: Colors.white,
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(u.name, style: display(20)),
              Text('${u.studentId} · ${u.email}', style: const TextStyle(color: C.muted)),
              const SizedBox(height: 12),
              StreamBuilder<Wallet>(
                stream: Db.wallet(u.id),
                builder: (context, w) => Column(children: [
                  KeyValue('Available credit', rm(w.data?.available ?? 0)),
                  KeyValue('Held for bookings', rm(w.data?.reserved ?? 0)),
                ]),
              ),
              const SizedBox(height: 16),
              u.status == 'suspended'
                  ? FilledButton(
                      onPressed: () async {
                        await guard(sheet, () => AccountService.setUserStatus(u, 'active'), success: 'Account reactivated.');
                        if (sheet.mounted) Navigator.pop(sheet);
                      },
                      child: const Text('Reactivate account'),
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: C.badFg),
                      onPressed: () async {
                        await guard(sheet, () => AccountService.setUserStatus(u, 'suspended'), success: 'Account suspended.');
                        if (sheet.mounted) Navigator.pop(sheet);
                      },
                      child: const Text('Suspend account'),
                    ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  final ok = await _confirm(sheet, 'Make ${u.name} an admin?',
                      'They will open the Facilities Management screens instead of the student app, and can approve drivers, issue refunds and add other admins.');
                  if (!ok || !sheet.mounted) return;
                  await guard(sheet, () => AccountService.setRole(u, Role.admin), success: '${u.name} is now an admin.');
                  if (sheet.mounted) Navigator.pop(sheet);
                },
                child: const Text('Make admin'),
              ),
            ]),
          ),
        ),
      );

  Future<void> _adminActions(BuildContext context, AppUser u) {
    final isMe = u.id == AccountService.auth.currentUser?.uid;
    return showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(u.name, style: display(20)),
            Text(u.email, style: const TextStyle(color: C.muted)),
            const SizedBox(height: 16),
            if (isMe)
              const Note('This is you. Another admin has to change your access.', icon: Icons.info_outline)
            else
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: C.badFg),
                onPressed: () async {
                  final ok = await _confirm(sheet, 'Remove admin access?', '${u.name} becomes a student account.');
                  if (!ok || !sheet.mounted) return;
                  await guard(sheet, () => AccountService.setRole(u, Role.student), success: 'Admin access removed.');
                  if (sheet.mounted) Navigator.pop(sheet);
                },
                child: const Text('Remove admin access'),
              ),
          ]),
        ),
      ),
    );
  }

  static Future<bool> _confirm(BuildContext context, String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Confirm')),
          ],
        ),
      ) ??
      false;
}

class _AddAdminSheet extends StatefulWidget {
  const _AddAdminSheet();
  @override
  State<_AddAdminSheet> createState() => _AddAdminSheetState();
}

class _AddAdminSheetState extends State<_AddAdminSheet> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Add admin', style: display(20)),
            const SizedBox(height: 4),
            const Text('For Facilities Management staff. Any email domain works.', style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 14),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 12),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Temporary password', hintText: 'At least 8 characters'),
            ),
            const SizedBox(height: 10),
            const Note('Give them the temporary password in person. They should change it with "Forgot password?" on the sign-in screen.',
                icon: Icons.lock_outline),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await guard(
                        context,
                        () => AccountService.createAdmin(name: _name.text, email: _email.text, tempPassword: _password.text),
                        success: '${_name.text.trim()} added as admin.',
                      );
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) Navigator.pop(context);
                    },
              child: const Text('Create admin account'),
            ),
          ]),
        ),
      );
}
