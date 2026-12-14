import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';
import 'admin_users.dart';

/// Driver application review: tick each document, then approve or ask for changes.
class AdminApprovalScreen extends StatefulWidget {
  final AppUser driver;
  const AdminApprovalScreen({super.key, required this.driver});
  @override
  State<AdminApprovalScreen> createState() => _AdminApprovalScreenState();
}

class _AdminApprovalScreenState extends State<AdminApprovalScreen> {
  final _note = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: Db.user(widget.driver.id),
      builder: (context, uSnap) {
        final d = uSnap.data ?? widget.driver;
        return Scaffold(
          appBar: AppBar(title: const Text('Driver application')),
          body: StreamBuilder<Vehicle?>(
            stream: Db.vehicle(d.vehicleId),
            builder: (context, vSnap) {
              final v = vSnap.data;
              final allTicked = v != null && v.documents.values.every((x) => x);
              return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                AppCard(
                  child: Row(children: [
                    Initials(d.name, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(d.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        Text(d.phone, style: const TextStyle(color: C.muted)),
                        Text(d.email, style: const TextStyle(color: C.muted, fontSize: 13)),
                        const SizedBox(height: 6),
                        Pill(AdminUsersScreen.statusOf(d).$1, AdminUsersScreen.statusOf(d).$2),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (v != null)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(v.plate, style: display(22)),
                      Text('${v.model} · ${v.capacity} passenger seats', style: const TextStyle(color: C.muted)),
                    ]),
                  ),
                const SizedBox(height: 16),
                const SectionTitle('Documents checked in person'),
                if (v == null) const EmptyState('No vehicle on this application.'),
                if (v != null)
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (final (i, e) in v.documents.entries.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        CheckboxListTile(
                          value: e.value,
                          title: Text(e.key, style: const TextStyle(fontSize: 14)),
                          subtitle: Text(e.value ? 'Verified' : 'Not checked yet', style: const TextStyle(fontSize: 12)),
                          onChanged: (x) => guard(context, () => AccountService.setDocumentChecked(v, e.key, x ?? false)),
                        ),
                      ],
                    ]),
                  ),
                const SizedBox(height: 12),
                const Note('This prototype has no file uploads. Check the originals at the office and tick each one here.', icon: Icons.info_outline),
                const SizedBox(height: 16),
                TextField(controller: _note, maxLines: 3, decoration: const InputDecoration(labelText: 'Note to driver (required to ask for changes)', alignLabelWithHint: true)),
                const SizedBox(height: 16),
                if (d.status != 'active')
                  FilledButton(
                    onPressed: !allTicked
                        ? null
                        : () async {
                            final ok = await guard(context, () => AccountService.decideDriver(d, v, approve: true, note: _note.text), success: '${d.name} approved.');
                            if (ok && context.mounted) Navigator.pop(context);
                          },
                    child: Text(allTicked ? 'Approve driver' : 'Tick every document to approve'),
                  ),
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: C.badFg),
                  onPressed: () async {
                    final ok = await guard(context, () => AccountService.decideDriver(d, v, approve: false, note: _note.text), success: 'Driver asked for changes.');
                    if (ok && context.mounted) Navigator.pop(context);
                  },
                  child: Text(d.status == 'active' ? 'Revoke approval' : 'Ask for changes'),
                ),
              ]);
            },
          ),
        );
      },
    );
  }
}
