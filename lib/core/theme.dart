import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/theme_provider.dart';

class TfcColors {
  static const Color background = Color(0xFF0D1321); // Midnight Aurora deep navy
  static const Color surfaceDim = Color(0xFF11192C); // Glass dark surface
  static const Color surfaceContainer = Color(0xFF162036);
  static const Color surfaceContainerHigh = Color(0xFF1E2A45);

  static const Color primary = Color(0xFF14B8A6); // Calm Fintech Teal
  static const Color onPrimary = Color(0xFF042F2E);
  static const Color primaryContainer = Color(0xFFCCFBF1);

  static const Color secondary = Color(0xFF38BDF8); // Soft Aurora Sky
  static const Color onSecondary = Color(0xFF082F49);

  static const Color onSurface = Color(0xFFF1F5F9);
  static const Color onSurfaceVariant = Color(0xFF94A3B8);
  static const Color outline = Color(0xFF334155);

  static const Color error = Color(0xFFF43F5E);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);

  static const Color glassFill = Color(0x0DFFFFFF); // ~5% white
  static const Color glassFillStrong = Color(0x16FFFFFF); // ~8.5% white
  static const Color glassBorder = Color(0x1AFFFFFF); // ~10% white
}

class TfcTheme {
  // Static final singleton — created once, never re-allocated on rebuild
  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colors.transparent,
    primaryColor: TfcColors.primary,
    colorScheme: const ColorScheme.dark(
      primary: TfcColors.primary,
      onPrimary: TfcColors.onPrimary,
      secondary: TfcColors.secondary,
      onSecondary: TfcColors.onSecondary,
      surface: TfcColors.surfaceDim,
      onSurface: TfcColors.onSurface,
      error: TfcColors.error,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF11192C),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: TfcColors.glassBorder, width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: TfcColors.primary,
        foregroundColor: TfcColors.onPrimary,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: TfcColors.onSurface,
        backgroundColor: TfcColors.glassFill,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        side: const BorderSide(color: TfcColors.glassBorder, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: TfcColors.primary,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    // Using system font (no HTTP download) — fast on all devices
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 44,
        fontWeight: FontWeight.bold,
        color: TfcColors.primaryContainer,
        letterSpacing: -0.88,
      ),
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w600,
        color: TfcColors.primary,
        letterSpacing: -0.3,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: TfcColors.onSurface,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: TfcColors.onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: TfcColors.onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: TfcColors.primary,
        letterSpacing: 0.7,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TfcColors.glassFill,
      isDense: true,
      hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
      labelStyle: const TextStyle(color: TfcColors.onSurfaceVariant, fontSize: 12),
      floatingLabelStyle: const TextStyle(color: TfcColors.primary, fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: TfcColors.glassBorder, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: TfcColors.glassBorder, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: TfcColors.primary, width: 1.4),
      ),
    ),
  );

  // Modern Theme (Midnight Aurora Liquid Glass)
  static final ThemeData modernTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colors.transparent,
    primaryColor: TfcColors.primary,
    colorScheme: const ColorScheme.dark(
      primary: TfcColors.primary,
      onPrimary: TfcColors.onPrimary,
      secondary: TfcColors.secondary,
      onSecondary: TfcColors.onSecondary,
      surface: TfcColors.surfaceDim,
      onSurface: TfcColors.onSurface,
      error: TfcColors.error,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF11192C),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: TfcColors.glassBorder, width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: TfcColors.primary,
        foregroundColor: TfcColors.onPrimary,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: TfcColors.onSurface,
        backgroundColor: TfcColors.glassFill,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        side: const BorderSide(color: TfcColors.glassBorder, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 44,
        fontWeight: FontWeight.bold,
        color: Color(0xFFD4AF37),
        letterSpacing: -0.88,
      ),
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: Color(0xFF00E5FF),
        letterSpacing: -0.3,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: Color(0xFFF8FAFC),
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: Color(0xFFF8FAFC),
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: Color(0xFF94A3B8),
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: Color(0xFFD4AF37),
        letterSpacing: 0.7,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF131C2E),
      isDense: true,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 11),
      labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
      floatingLabelStyle: const TextStyle(color: Color(0xFF00E5FF), fontSize: 11),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0x3300E5FF), width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0x22FFFFFF), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
      ),
    ),
  );
}

// =============================================================================
// GLOBAL GLASS BACKGROUND
// =============================================================================

class TfcGlassBackground extends ConsumerWidget {
  final Widget child;

  const TfcGlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;
    final screenW = MediaQuery.sizeOf(context).width;
    final screenH = MediaQuery.sizeOf(context).height;

    // ─── MIDNIGHT AURORA LIQUID GLASS BACKGROUND ───
    return Container(
      decoration: const BoxDecoration(color: TfcColors.background),
      child: Stack(
        children: [
          // Soft Aurora Teal glow — top center
          Positioned(
            top: -screenH * 0.22,
            left: screenW * 0.1,
            right: screenW * 0.1,
            child: Container(
              height: screenH * 0.55,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    TfcColors.primary.withValues(alpha: isModern ? 0.18 : 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Subtle Sky glow — top left
          Positioned(
            top: screenH * 0.05,
            left: -screenW * 0.15,
            child: Container(
              width: screenW * 0.65,
              height: screenH * 0.45,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    TfcColors.secondary.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Soft deep glow — bottom right
          Positioned(
            bottom: -screenH * 0.18,
            right: -screenW * 0.12,
            child: Container(
              width: screenW * 0.65,
              height: screenH * 0.45,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    TfcColors.primary.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Subtle Central Watermark Logo
          Center(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.045,
                child: Image.asset(
                  'assets/images/logo.png',
                  width: screenW > 800 ? screenW * 0.42 : screenW * 0.72,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

// =============================================================================
// INTERACTIVE GLOW WIDGET - Hover effect for neon glow
// =============================================================================

class InteractiveGlowWidget extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final VoidCallback? onTap;

  const InteractiveGlowWidget({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.onTap,
  });

  @override
  State<InteractiveGlowWidget> createState() => _InteractiveGlowWidgetState();
}

class _InteractiveGlowWidgetState extends State<InteractiveGlowWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            boxShadow: [
              BoxShadow(
                color: _isHovered 
                    ? TfcColors.primary.withValues(alpha: 0.15) 
                    : Colors.transparent,
                blurRadius: 16,
                spreadRadius: 1,
              ),
            ],
          ),
          child: AnimatedScale(
            scale: _isHovered ? 1.015 : 1.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// GLASS CARD
// =============================================================================

class GlassCard extends StatelessWidget {
  final Widget child;
  final double blur;
  final double borderRadius;
  final Color borderColor;
  final Color fillColor;
  final List<BoxShadow>? shadow;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  const GlassCard({
    super.key,
    required this.child,
    this.blur = 14,
    this.borderRadius = 18,
    this.borderColor = TfcColors.glassBorder,
    this.fillColor = TfcColors.glassFill,
    this.shadow,
    this.padding,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Padding(
      padding: padding ?? const EdgeInsets.all(20),
      child: child,
    );

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor,
          width: 1,
        ),
        boxShadow: shadow ?? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: blur > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: content,
              )
            : content,
      ),
    );
  }
}

// =============================================================================
// GLASS SIDEBAR
// =============================================================================

class GlassSidebar extends StatelessWidget {
  final Widget child;
  final double width;

  const GlassSidebar({
    super.key,
    required this.child,
    this.width = 260,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: width,
          decoration: const BoxDecoration(
            color: Color(0x990D1321),
            border: Border(
              right: BorderSide(
                color: TfcColors.glassBorder,
                width: 1,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

// =============================================================================
// GLASS BOTTOM NAV BAR
// =============================================================================

class GlassBottomNavBar extends StatelessWidget {
  final Widget child;

  const GlassBottomNavBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xAA0D1321),
            border: Border(
              top: BorderSide(
                color: TfcColors.glassBorder,
                width: 1,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

// =============================================================================
// GLASS APP BAR
// =============================================================================

class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;

  const GlassAppBar({super.key, this.title, this.actions});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0x880D1321),
            border: Border(
              bottom: BorderSide(
                color: TfcColors.glassBorder,
                width: 1,
              ),
            ),
          ),
          child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: title,
            actions: actions,
          ),
        ),
      ),
    );
  }
}
