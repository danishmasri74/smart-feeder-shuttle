import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Colours from the design canvas: navy + amber, blue for success. No green.
class C {
  static const navy = Color(0xFF14304F);
  static const navyMid = Color(0xFF23466F);
  static const ink = Color(0xFF0F1B2A);
  static const driverDark = Color(0xFF0F1B2A);
  static const driverCard = Color(0xFF1C2B3D);
  static const amber = Color(0xFFF5B83D);
  static const ground = Color(0xFFF5F7FA);
  static const border = Color(0xFFDCE3EA);
  static const inputBorder = Color(0xFFC5CED8);
  static const muted = Color(0xFF52606D);
  static const label = Color(0xFF3E4C5B);
  static const onNavyMuted = Color(0xFFC9D6E5);
  static const onDarkMuted = Color(0xFFA9B8C8);
  static const link = Color(0xFF1D5FB8);
  static const infoBg = Color(0xFFE8EEF6);
  static const okBg = Color(0xFFE3EDFB);
  static const okFg = Color(0xFF1D4F91);
  static const warnBg = Color(0xFFFFF1DC);
  static const warnFg = Color(0xFF8A4B08);
  static const badBg = Color(0xFFFDE8E1);
  static const badFg = Color(0xFF9A3412);
  static const neutralBg = Color(0xFFECEFF2);
  static const neutralFg = Color(0xFF3E4C5B);
}

/// A background/foreground pair for status pills.
class Tone {
  final Color bg, fg;
  const Tone(this.bg, this.fg);
  static const ok = Tone(C.okBg, C.okFg);
  static const warn = Tone(C.warnBg, C.warnFg);
  static const bad = Tone(C.badBg, C.badFg);
  static const neutral = Tone(C.neutralBg, C.neutralFg);
  static const info = Tone(C.infoBg, C.navy);
}

TextStyle display(double size, {Color? color, FontWeight weight = FontWeight.w600}) =>
    GoogleFonts.spaceGrotesk(fontSize: size, fontWeight: weight, color: color ?? C.ink, height: 1.1);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.navy, primary: C.navy, secondary: C.amber, surface: Colors.white),
    scaffoldBackgroundColor: C.ground,
  );
  return base.copyWith(
    textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: C.ink, displayColor: C.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: C.ground,
      foregroundColor: C.navy,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: display(20),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.inputBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.inputBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.navy, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.ink,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: C.inputBorder),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: C.infoBg,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => GoogleFonts.inter(
          fontSize: 11, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
          color: s.contains(WidgetState.selected) ? C.navy : C.muted)),
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? C.navy : C.muted)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

// ---------- formatting ----------
final _rm = NumberFormat('#,##0.00');
String rm(num v) => 'RM ${_rm.format(v)}';
String hm(DateTime d) => DateFormat('HH:mm').format(d);
String students(int n) => '$n student${n == 1 ? '' : 's'}';
String dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == -1) return 'Yesterday';
  if (diff == 1) return 'Tomorrow';
  return DateFormat('d MMM').format(d);
}

// ---------- shared widgets ----------
class Pill extends StatelessWidget {
  final String text;
  final Tone tone;
  const Pill(this.text, this.tone, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tone.fg)),
      );
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? borderColor;
  final VoidCallback? onTap;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.borderColor = C.border, this.onTap});
  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: box));
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          ?trailing,
        ]),
      );
}

class CapsLabel extends StatelessWidget {
  final String text;
  const CapsLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 4),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: 0.7)),
      );
}

class Note extends StatelessWidget {
  final String text;
  final Tone tone;
  final IconData? icon;
  const Note(this.text, {super.key, this.tone = Tone.info, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) Padding(padding: const EdgeInsets.only(right: 10, top: 1), child: Icon(icon, size: 18, color: tone.fg)),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.5, color: tone.fg))),
        ]),
      );
}

/// Four little bars showing how many seats are taken.
class SeatBars extends StatelessWidget {
  final int taken, capacity;
  final double width;
  const SeatBars({super.key, required this.taken, required this.capacity, this.width = 22});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < capacity; i++)
            Container(
              margin: const EdgeInsets.only(right: 4),
              width: width,
              height: 8,
              decoration: BoxDecoration(color: i < taken ? C.amber : C.border, borderRadius: BorderRadius.circular(4)),
            ),
        ],
      );
}

class KeyValue extends StatelessWidget {
  final String k, v;
  final bool bold;
  final Color? vColor;
  const KeyValue(this.k, this.v, {super.key, this.bold = false, this.vColor});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          // The label keeps its width; a long value (e.g. a transaction id) is cut short instead.
          Text(k, style: TextStyle(fontSize: 14, color: bold ? C.ink : C.muted, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(v,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: vColor)),
          ),
        ]),
      );
}

class Stat extends StatelessWidget {
  final String label, value;
  final Color bg, labelColor, valueColor;
  const Stat(this.label, this.value, {super.key, this.bg = Colors.white, this.labelColor = C.muted, this.valueColor = C.ink});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: bg == Colors.white ? Border.all(color: C.border) : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12, color: labelColor)),
          const SizedBox(height: 2),
          Text(value, style: display(20, color: valueColor)),
        ]),
      );
}

class Initials extends StatelessWidget {
  final String name;
  final double size;
  final Color bg, fg;
  const Initials(this.name, {super.key, this.size = 42, this.bg = C.infoBg, this.fg = C.navy});
  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final ini = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(ini, style: TextStyle(fontWeight: FontWeight.w700, color: fg, fontSize: size * 0.34)),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String text;
  const EmptyState(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13))),
      );
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? C.badFg : C.navy,
  ));
}

/// Runs [action], shows its error message (if any) as a snackbar.
Future<bool> guard(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) toast(context, success);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, e is AppError ? e.message : 'Something went wrong: $e', error: true);
    return false;
  }
}

class AppError implements Exception {
  final String message;
  AppError(this.message);
  @override
  String toString() => message;
}
