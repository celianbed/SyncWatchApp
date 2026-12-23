// Charte graphique Sync Watch, en sombre.
// Titres Sora · UI Inter · Rayons 12-16 px · Affiches 2:3.
//
// Le violet se mérite : l'action principale d'un écran, une progression, un
// réglage allumé, l'onglet ouvert. L'or, c'est les étoiles. Tout le reste est
// neutre, et la couleur vient des affiches (cf. widgets/fond_glace.dart).
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'widgets/fond_glace.dart';

abstract final class CouleursSW {
  static const fond = Color(0xFF0D1424);

  /// Opaque : les feuilles, les menus, les messages, une affiche absente.
  static const surface = Color(0xFF1B2538);

  /// Posée sur la page : translucide, elle laisse passer la lumière du fond.
  static const glace = Color(0x17E2EAF8);

  /// La même, sous l'option choisie.
  static const glaceActive = Color(0x47E2EAF8);

  static const accent = Color(0xFF8656F4);

  /// L'accent en texte ou en icône : plus clair, pour rester lisible.
  static const accentClair = Color(0xFFB69DFF);
  static const etoile = Color(0xFFE3B65B);
  static const succes = Color(0xFF7DBE9A);
  static const texte = Color(0xFFF4F5FB);
  static const texteSecondaire = Color(0xFFB4BCCB);
  static const danger = Color(0xFFE5706E);
}

ThemeData themeSyncWatch() {
  final schema = const ColorScheme.dark(
    primary: CouleursSW.accent,
    onPrimary: Colors.white,
    secondary: CouleursSW.etoile,
    onSecondary: CouleursSW.fond,
    tertiary: CouleursSW.succes,
    surface: CouleursSW.surface,
    onSurface: CouleursSW.texte,
    onSurfaceVariant: CouleursSW.texteSecondaire,
    error: CouleursSW.danger,
  );

  final typo = TextTheme(
    // Titre écran — Sora Bold 28
    headlineMedium: GoogleFonts.sora(
        fontSize: 28, fontWeight: FontWeight.w700, color: CouleursSW.texte),
    // Titre section — Sora SemiBold 20
    titleLarge: GoogleFonts.sora(
        fontSize: 20, fontWeight: FontWeight.w600, color: CouleursSW.texte),
    // Titre de carte — Sora SemiBold 15
    titleMedium: GoogleFonts.sora(
        fontSize: 15, fontWeight: FontWeight.w600, color: CouleursSW.texte),
    // Corps — Inter Regular 15
    bodyMedium: GoogleFonts.inter(fontSize: 15, color: CouleursSW.texte),
    // Légende — Inter Regular 13
    bodySmall:
        GoogleFonts.inter(fontSize: 13, color: CouleursSW.texteSecondaire),
    labelLarge: GoogleFonts.inter(
        fontSize: 15, fontWeight: FontWeight.w600, color: CouleursSW.texte),
    labelSmall: GoogleFonts.inter(
        fontSize: 11, color: CouleursSW.texteSecondaire, letterSpacing: 0),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    // la page est peinte par PageGlace, sous l'écran
    scaffoldBackgroundColor: Colors.transparent,
    // une puce se peint sur la couleur de toile : opaque, elle cacherait le fond
    canvasColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: PageGlace(),
        TargetPlatform.android: PageGlaceAndroid(),
      },
    ),
    textTheme: typo,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: typo.titleLarge,
      iconTheme: const IconThemeData(color: CouleursSW.texte),
    ),
    cardTheme: const CardThemeData(
      color: CouleursSW.glace,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: AreteGlace(
          borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CouleursSW.glace,
      hintStyle: GoogleFonts.inter(fontSize: 15, color: CouleursSW.texteSecondaire),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: CouleursSW.accent, width: 1.5)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: CouleursSW.accent,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(48),
        shape: const AreteGlace(
            borderRadius: BorderRadius.all(Radius.circular(14))),
        textStyle:
            GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    // même dessin que le bouton principal, à la taille de son texte
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CouleursSW.accent,
        foregroundColor: Colors.white,
        shape: const AreteGlace(
            borderRadius: BorderRadius.all(Radius.circular(14))),
        textStyle:
            GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: CouleursSW.glace,
      selectedColor: CouleursSW.glaceActive,
      showCheckmark: false,
      side: BorderSide.none,
      shape: StadiumBorder(),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CouleursSW.texte,
        side: BorderSide(color: Colors.white.withValues(alpha: .18)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: CouleursSW.texteSecondaire,
        textStyle:
            GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: CouleursSW.surface,
      indicatorColor: CouleursSW.glaceActive,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith((etats) =>
          GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: etats.contains(WidgetState.selected)
                  ? CouleursSW.accentClair
                  : CouleursSW.texteSecondaire)),
      iconTheme: WidgetStateProperty.resolveWith((etats) => IconThemeData(
          size: 22,
          color: etats.contains(WidgetState.selected)
              ? CouleursSW.accentClair
              : CouleursSW.texteSecondaire)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: CouleursSW.accent,
      linearTrackColor: Color(0x24E6EEFF),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: CouleursSW.surface,
      contentTextStyle: typo.bodyMedium,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: CouleursSW.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    dividerTheme:
        DividerThemeData(color: Colors.white.withValues(alpha: .06)),
  );
}
