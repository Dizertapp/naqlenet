
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color primaryColor = Color(0xFF1A237E);
  static const Color accentColor = Color(0xFFEE8B60);
  static const Color tertiaryColor = Color(0xFF3949AB);
  static const Color secondaryBackground = Colors.white;
  static const Color primaryBackground = Color(0xFFF5F5F5);
  static const Color alternate = Color(0xFFE0E0E0);
  static const Color primaryText = Color(0xFF212121);
  static const Color secondaryText = Color(0xFF757575);
  static const Color info = Colors.white;

  static ThemeData get lightTheme {
    return ThemeData(
      primaryColor: primaryColor,
      colorScheme: ColorScheme.light(
        primary: primaryColor,
        secondary: accentColor,
        tertiary: tertiaryColor,
        background: primaryBackground,
        surface: secondaryBackground,
        onPrimary: info,
        onSecondary: Colors.white,
        onBackground: primaryText,
        onSurface: primaryText,
        error: Colors.red,
        onError: Colors.white,
      ),
      scaffoldBackgroundColor: primaryBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: primaryColor,
        elevation: 2,
        titleTextStyle: GoogleFonts.almarai(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      textTheme: TextTheme(
        displaySmall: GoogleFonts.almarai(
            fontSize: 34, fontWeight: FontWeight.normal, color: primaryText),
        headlineMedium: GoogleFonts.almarai(
            fontSize: 24, fontWeight: FontWeight.bold, color: primaryText),
        titleLarge: GoogleFonts.cairo(
            fontSize: 22, fontWeight: FontWeight.bold, color: primaryText),
        titleMedium: GoogleFonts.cairo(
            fontSize: 16, fontWeight: FontWeight.w600, color: primaryText),
        titleSmall: GoogleFonts.cairo(
            fontSize: 14, fontWeight: FontWeight.w600, color: primaryText),
        bodyLarge: GoogleFonts.almarai(
            fontSize: 16, fontWeight: FontWeight.normal, color: primaryText),
        bodyMedium: GoogleFonts.almarai(
            fontSize: 14, fontWeight: FontWeight.normal, color: primaryText),
        bodySmall: GoogleFonts.almarai(
            fontSize: 12, fontWeight: FontWeight.normal, color: secondaryText),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: Colors.white,
          minimumSize: Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.almarai(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: secondaryBackground,
        contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        hintStyle: GoogleFonts.almarai(color: secondaryText),
      ),
    );
  }
}
