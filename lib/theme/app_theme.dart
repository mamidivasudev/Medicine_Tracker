import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // ── Backgrounds ──────────────────────────────────────────
  static const Color bgWhite    = Color(0xFFF5F7FA); // soft cool off-white
  static const Color bgSurface  = Color(0xFFFFFFFF); // pure white cards
  static const Color bgSubtle   = Color(0xFFF0F4F8); // very light grey-blue

  // ── Primary Accent — Mint/Teal ───────────────────────────
  static const Color primary        = Color(0xFF00B894); // vibrant mint
  static const Color primaryLight   = Color(0xFF55EFC4); // light mint
  static const Color primaryDark    = Color(0xFF00897B); // deep teal
  static const Color primarySurface = Color(0xFFE8F8F5); // mint tint bg

  // ── Secondary – Coral/Salmon ─────────────────────────────
  static const Color secondary      = Color(0xFFFF7675); // coral
  static const Color secondaryLight = Color(0xFFFFABAB); // soft coral

  // ── Semantic ──────────────────────────────────────────────
  static const Color coral   = Color(0xFFFF7675); // danger / rose
  static const Color amber   = Color(0xFFFDAB39); // warning
  static const Color green   = Color(0xFF00B894); // success = primary
  static const Color blue    = Color(0xFF0984E3); // info
  static const Color purple   = Color(0xFF6C5CE7); // premium
  static const Color lavender = Color(0xFFA29BFE); // lavender/violet

  // ── Text ──────────────────────────────────────────────────
  static const Color textPrimary  = Color(0xFF1A202C); // deep charcoal
  static const Color textSecondary= Color(0xFF4A5568); // medium grey
  static const Color textSubtle   = Color(0xFF9CA3AF); // light grey

  // ── Borders & Dividers ────────────────────────────────────
  static const Color borderLight  = Color(0xFFE2E8F0);
  static const Color borderMedium = Color(0xFFCBD5E0);

  // ── Shadows ───────────────────────────────────────────────
  static const Color shadowSoft   = Color(0x14000000); // 8% black
  static const Color shadowMedium = Color(0x1F000000); // 12% black

  // ── Gradients ─────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00B894), Color(0xFF00897B)],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00B894), Color(0xFF0984E3)],
  );

  static const LinearGradient warmGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF7675), Color(0xFFFDAB39)],
  );

  static const LinearGradient purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6C5CE7), Color(0xFF0984E3)],
  );

  // ── Member avatar palette ─────────────────────────────────
  static const List<Color> avatarColors = [
    Color(0xFF00B894), // mint
    Color(0xFF0984E3), // blue
    Color(0xFF6C5CE7), // purple
    Color(0xFFFDAB39), // amber
    Color(0xFFFF7675), // coral
    Color(0xFF00CEC9), // cyan
    Color(0xFFE17055), // orange
    Color(0xFFA29BFE), // lavender
  ];

  // Legacy dark theme aliases for backward compatibility in widgets
  static const Color navyDark    = bgWhite;
  static const Color navyMid     = bgSubtle;
  static const Color navyLight   = borderLight;
  static const Color teal        = primary;
  static const Color tealLight   = primaryLight;
  static const Color tealDark    = primaryDark;
  static const Color cardDark    = bgSurface;
  static const Color textOnDark  = textPrimary;
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData.light(useMaterial3: true).copyWith(
      colorScheme: const ColorScheme.light(
        primary:     AppColors.primary,
        onPrimary:   Colors.white,
        secondary:   AppColors.secondary,
        onSecondary: Colors.white,
        surface:     AppColors.bgSurface,
        onSurface:   AppColors.textPrimary,
        error:       AppColors.coral,
        onError:     Colors.white,
        outline:     AppColors.borderLight,
      ),
      scaffoldBackgroundColor: AppColors.bgWhite,
      textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme).copyWith(
        displayLarge: GoogleFonts.inter(
          fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
        ),
        displayMedium: GoogleFonts.inter(
          fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
        ),
        headlineLarge: GoogleFonts.inter(
          fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
        ),
        headlineMedium: GoogleFonts.inter(
          fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        titleLarge: GoogleFonts.inter(
          fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
        ),
        titleMedium: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary,
        ),
        bodyLarge: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textPrimary,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSecondary,
        ),
        labelLarge: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary,
          letterSpacing: 0.3,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bgSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.shadowSoft,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        actionsIconTheme: const IconThemeData(color: AppColors.textSecondary),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderLight),
        ),
        margin: EdgeInsets.zero,
        shadowColor: AppColors.shadowSoft,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.coral, width: 2),
        ),
        labelStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
        hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSubtle),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: StadiumBorder(),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderLight,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.bgSurface,
        shadowColor: AppColors.shadowMedium,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
        titleTextStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
        subtitleTextStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textSubtle),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.bgSubtle,
        selectedColor: AppColors.primarySurface,
        labelStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textPrimary),
        side: const BorderSide(color: AppColors.borderLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: AppColors.borderMedium, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        contentTextStyle: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
      ),
    );
  }

  // Keep old getter name working
  static ThemeData get darkTheme => lightTheme;
}
