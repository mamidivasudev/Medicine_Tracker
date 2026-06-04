import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // ── Backgrounds ──────────────────────────────────────────
  static const Color navyDark  = Color(0xFF0B0D1A); // deep space black
  static const Color navyMid   = Color(0xFF12152B); // dark indigo
  static const Color navyLight = Color(0xFF1C2040); // soft indigo border

  // ── Primary Accent — Soft Indigo/Violet ──────────────────
  static const Color teal      = Color(0xFF818CF8); // periwinkle indigo
  static const Color tealLight = Color(0xFFA5B4FC); // soft lavender
  static const Color tealDark  = Color(0xFF4F46E5); // deep indigo

  // ── Surface ───────────────────────────────────────────────
  static const Color cardDark  = Color(0xFF161929); // card bg
  static const Color cardLight = Color(0xFFFFFFFF);

  // ── Semantic ──────────────────────────────────────────────
  static const Color coral     = Color(0xFFF87171); // rose red
  static const Color amber     = Color(0xFFFBBF24); // warm amber
  static const Color green     = Color(0xFF34D399); // emerald
  static const Color lavender  = Color(0xFFE879F9); // fuchsia

  // ── Text ──────────────────────────────────────────────────
  static const Color textOnDark = Color(0xFFE2E8F0); // soft white
  static const Color textSubtle = Color(0xFF64748B); // slate
  static const Color textOnLight = Color(0xFF0B0D1A);

  // ── Gradients ─────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyDark, navyMid],
  );

  static const LinearGradient tealGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, tealDark],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navyMid, navyLight],
  );

  // ── Member avatar palette ─────────────────────────────────
  static const List<Color> avatarColors = [
    Color(0xFF818CF8), // indigo
    Color(0xFFE879F9), // fuchsia
    Color(0xFF34D399), // emerald
    Color(0xFFFBBF24), // amber
    Color(0xFF38BDF8), // sky blue
    Color(0xFFF87171), // rose
    Color(0xFFA78BFA), // violet
    Color(0xFF6EE7B7), // teal green
  ];
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData.dark(useMaterial3: true).copyWith(
      colorScheme: const ColorScheme.dark(
        primary:     AppColors.teal,
        onPrimary:   Colors.white,
        secondary:   AppColors.tealLight,
        onSecondary: AppColors.navyDark,
        surface:     AppColors.navyMid,
        onSurface:   AppColors.textOnDark,
        error:       AppColors.coral,
        onError:     Colors.white,
        outline:     AppColors.navyLight,
      ),
      scaffoldBackgroundColor: AppColors.navyDark,
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
        displayLarge: GoogleFonts.inter(
          fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textOnDark,
        ),
        displayMedium: GoogleFonts.inter(
          fontSize: 26, fontWeight: FontWeight.w600, color: AppColors.textOnDark,
        ),
        headlineLarge: GoogleFonts.inter(
          fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textOnDark,
        ),
        headlineMedium: GoogleFonts.inter(
          fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.textOnDark,
        ),
        titleLarge: GoogleFonts.inter(
          fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textOnDark,
        ),
        titleMedium: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textOnDark,
        ),
        bodyLarge: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textOnDark,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSubtle,
        ),
        labelLarge: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textOnDark,
          letterSpacing: 0.3,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.navyDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textOnDark,
        ),
        iconTheme: const IconThemeData(color: AppColors.textOnDark),
        actionsIconTheme: const IconThemeData(color: AppColors.textOnDark),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.teal,
          side: const BorderSide(color: AppColors.teal),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.teal,
          textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.navyLight.withValues(alpha: 0.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.navyLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.navyLight.withValues(alpha: 0.8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.teal, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.coral, width: 2),
        ),
        labelStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSubtle),
        hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSubtle),
        prefixIconColor: AppColors.textSubtle,
        suffixIconColor: AppColors.textSubtle,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.teal,
        foregroundColor: Colors.white,
        elevation: 6,
        shape: CircleBorder(),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.navyLight,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.navyLight,
        contentTextStyle: GoogleFonts.inter(color: AppColors.textOnDark, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.navyDark,
      ),
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        iconColor: AppColors.textSubtle,
        textColor: AppColors.textOnDark,
        titleTextStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textOnDark),
        subtitleTextStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textSubtle),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.navyLight,
        selectedColor: AppColors.teal.withValues(alpha: 0.2),
        labelStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textOnDark),
        side: const BorderSide(color: AppColors.navyLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.teal;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: AppColors.textSubtle, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}
