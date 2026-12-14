import 'package:flutter/widgets.dart';

import '../models.dart';

/// Gives every screen the signed-in user's live profile.
class Session extends InheritedWidget {
  final AppUser user;
  const Session({super.key, required this.user, required super.child});

  static AppUser of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Session>()!.user;

  @override
  bool updateShouldNotify(Session old) => old.user != user;
}
