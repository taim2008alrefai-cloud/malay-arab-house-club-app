import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const green = Color(0xFF1F4D3A);
  static const greenSoft = Color(0xFFE5EFE8);
  static const cream = Color(0xFFF6F2E9);
  static const gold = Color(0xFFC9A227);
  static const goldSoft = Color(0xFFFBF1D6);
  static const red = Color(0xFFC0392B);
  static const redSoft = Color(0xFFFBE4E1);
  static const grey = Color(0xFF6B6B6B);
  static const greySoft = Color(0xFFEDEDED);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      secondary: AppColors.gold,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: AppColors.cream,
  );
  final radius = BorderRadius.circular(14);
  return base.copyWith(
    textTheme: GoogleFonts.tajawalTextTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.green,
      foregroundColor: Colors.white,
      centerTitle: true,
      titleTextStyle: GoogleFonts.tajawal(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: Color(0xFFE8E2D4))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: GoogleFonts.tajawal(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: radius),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Color(0xFFDCD5C5))),
    ),
  );
}

/// "اليوم، 4:00 مساءً" / "غداً، 12:30 مساءً" / "15/12، 9:00 صباحاً"
String formatDue(DateTime? d, {DateTime? now}) {
  if (d == null) return 'بدون موعد';
  final n = now ?? DateTime.now();
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  final day = switch (diff) {
    0 => 'اليوم',
    1 => 'غداً',
    -1 => 'أمس',
    _ => '${d.day}/${d.month}',
  };
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  final period = d.hour < 12 ? 'صباحاً' : 'مساءً';
  return '$day، $h:$m $period';
}
