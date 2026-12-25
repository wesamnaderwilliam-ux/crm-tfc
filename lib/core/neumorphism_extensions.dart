import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

// =============================================================================
// NEUMORPHISM COLOR PALETTE
// =============================================================================

class NeumorphismColors {
  // Base colors for neumorphism effect
  static const Color lightShadow = Color(0xFFFFFFFF); // #FFFFFF
  static const Color darkShadow = Color(0xFF0D1321); // Midnight Aurora deep navy
  
  // Neumorphism surface colors
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color darkSurface = Color(0xFF1A2234);
  
  // Soft neumorphism tones
  static const Color lightRaised = Color(0xFFFFFFFF);
  static const Color darkRaised = Color(0xFF151C2B);
  
  // Border colors
  static const Color lightBorder = Color(0xFFE0E8F0);
  static const Color darkBorder = Color(0xFF3A4B6B);
  
  // Text colors optimized for neumorphism
  static const Color lightText = Color(0xFF1E293B);
  static const Color darkText = Color(0xF0F8FAFC);
  
  // Highlight and inset for neumorphism toggle
  static const Color lightHighlight = Color(0xFFFFFFFF);
  static const Color lightInset = Color(0xFFE2E8F0);
  static const Color darkHighlight = Color(0xFF1E2A45);
  static const Color darkInset = Color(0xFF0D1321);
}

// =============================================================================
// NEUMORPHISM CARD WIDGET
// =============================================================================

/// Neumorphism card that can show either "light" or "dark" mode effect
/// Based on the light source direction determining the shadow sides
class NeumorphismCard extends StatelessWidget {
  final Widget child;
  final double elevation; // Positive = light from top-left, Negative = light from bottom-right
  final double borderRadius;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const NeumorphismCard({
    super.key,
    required this.child,
    this.elevation = 8, // Default light source direction
    this.borderRadius = 16,
    this.color,
    this.padding,
    this.margin,
  });

  /// Creates a card with light neumorphism (light from top-left)
  factory NeumorphismCard.light({required Widget child, double borderRadius = 16, Color? color}) {
    return NeumorphismCard(
      child: child,
      elevation: 8,
      borderRadius: borderRadius,
      color: color ?? NeumorphismColors.lightRaised,
    );
  }

  /// Creates a card with dark neumorphism (light from top-left on dark background)
  factory NeumorphismCard.dark({required Widget child, double borderRadius = 16, Color? color}) {
    return NeumorphismCard(
      child: child,
      elevation: 8,
      borderRadius: borderRadius,
      color: color ?? NeumorphismColors.darkRaised,
    );
  }

  /// Creates a card with inverted neumorphism (inset effect)
  factory NeumorphismCard.inverted({required Widget child, double borderRadius = 16, Color? color}) {
    return NeumorphismCard(
      child: child,
      elevation: -8, // Inset effect
      borderRadius: borderRadius,
      color: color ?? NeumorphismColors.darkSurface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? NeumorphismColors.darkRaised;
    final shadowColor = elevation > 0 
        ? NeumorphismColors.lightShadow.withValues(alpha: 0.4)
        : NeumorphismColors.darkShadow.withValues(alpha: 0.6);
    
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: elevation.abs() * 3,
            offset: const Offset(5, 5), // Light from top-left
          ),
          BoxShadow(
            color: color == NeumorphismColors.lightRaised 
                ? NeumorphismColors.darkShadow.withValues(alpha: 0.2) 
                : NeumorphismColors.lightShadow.withValues(alpha: 0.2),
            blurRadius: elevation.abs() * 3,
            offset: const Offset(-5, -5), // Inset highlight
          ),
        ],
      ),
      margin: margin,
      padding: padding ?? const EdgeInsets.all(16),
      child: child,
    );
  }
}

// =============================================================================
// NEUMORPHISM BUTTON
// =============================================================================

/// Neumorphism button with toggle effect
class NeumorphismButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final double elevation;
  final double borderRadius;
  final Color? color;
  final TextStyle? textStyle;
  final bool isActive; // For toggle state
  final Color? activeColor;
  final Color? inactiveColor;

  const NeumorphismButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.elevation = 6,
    this.borderRadius = 12,
    this.color,
    this.textStyle,
    this.isActive = false,
    this.activeColor,
    this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    final isLightMode = Theme.of(context).brightness == Brightness.light;
    final buttonColor = isActive ? (activeColor ?? NeumorphismColors.primary) : (inactiveColor ?? color ?? NeumorphismColors.darkSurface);
    final shadowColor = isActive 
        ? NeumorphismColors.lightShadow.withValues(alpha: 0.5) 
        : NeumorphismColors.darkShadow.withValues(alpha: 0.4);
    
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
      child: NeumorphismGlow(
        color: buttonColor,
        child: Text(
          label,
          style: textStyle ?? const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// NEUMORPHISM GLOW DECORATOR
// =============================================================================

/// Wrapper that adds neumorphism glow effect to any child
class NeumorphismGlow extends StatelessWidget {
  final Color color;
  final Widget child;
  final double blur;
  final double spread;

  const NeumorphismGlow({
    super.key,
    required this.color,
    required this.child,
    this.blur = 8,
    this.spread = 2,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: blur,
            spreadRadius: spread,
            offset: const Offset(3, 3),
          ),
          const BoxShadow(
            color: Colors.white10,
            blurRadius: 2,
            spreadRadius: 1,
            offset: Offset(-3, -3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(8),
      child: child,
    );
  }
}

// =============================================================================
// SWIPABLE SECTIONS LAYOUT
// =============================================================================

/// Controller for managing swiper section page changes
class SwiperSectionController extends ChangeNotifier {
  int _currentSection = 0;
  final int totalSections;

  SwiperSectionController({required this.totalSections});

  int get currentSection => _currentSection;

  set currentSection(int section) {
    if (section >= 0 && section < totalSections) {
      _currentSection = section;
      notifyListeners();
    }
  }

  // Jump to next section
  void nextSection() {
    if (_currentSection < totalSections - 1) {
      _currentSection++;
      notifyListeners();
    }
  }

  // Jump to previous section
  void previousSection() {
    if (_currentSection > 0) {
      _currentSection--;
      notifyListeners();
    }
  }

  // Jump to specific section
  void jumpTo(int section) {
    currentSection = section;
  }
}

// =============================================================================
// SWIPABLE CLIENT SECTIONS WIDGET
// =============================================================================

/// A swipeable container that allows users to swipe between different client detail sections
/// Each section can have its own content and header
class SwipableClientSections extends StatefulWidget {
  final List<Widget> sections; // List of section widgets
  final String? initialSection; // Optional initial section name
  final ValueChanged<int>? onSectionChanged; // Callback when section changes
  final Duration duration; // Animation duration
  final Curve curve; // Animation curve

  const SwipableClientSections({
    super.key,
    required this.sections,
    this.initialSection,
    this.onSectionChanged,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.easeInOut,
  });

  @override
  State<SwipableClientSections> createState() => _SwipableClientSectionsState();
}

class _SwipableClientSectionsState extends State<SwipableClientSections>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  int _currentIndex = 0;
  late SwiperSectionController _sectionController;

  @override
  void initState() {
    super.initState();
    _sectionController = SwiperSectionController(totalSections: widget.sections.length);
    
    // Set initial section if provided
    if (widget.initialSection != null) {
      final initialIndex = widget.sections.indexWhere(
        (section) => /* Check by key or index */ true,
      );
      _currentIndex = initialIndex ?? 0;
    } else {
      _currentIndex = 0;
    }

    _animationController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // Handle horizontal swipe left (go to next section)
  void _handleSwipeLeft() {
    _sectionController.nextSection();
    setState(() {
      _currentIndex = _sectionController.currentSection;
    });
  }

  // Handle horizontal swipe right (go to previous section)
  void _handleSwipeRight() {
    _sectionController.previousSection();
    setState(() {
      _currentIndex = _sectionController.currentSection;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        // Swipe threshold: minimum pixel distance
        const double minSwipeDistance = 50.0;
        if (details.primaryVelocity! > 0 && 
            details.primaryDelta!.abs() > minSwipeDistance) {
          // Swipe right - go to previous
          _handleSwipeRight();
        } else if (details.primaryVelocity! < 0 && 
                    details.primaryDelta!.abs() > minSwipeDistance) {
          // Swipe left - go to next
          _handleSwipeLeft();
        }
      },
      child: AnimatedSwitcher(
        duration: widget.duration,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: _currentIndex == 0 ? Offset(1, 0) : Offset(-1, 0),
              end: Offset(0, 0),
            ).animate(animation),
            child: child,
          );
        },
        child: NeumorphismCard(
          elevation: 8,
          child: widget.sections[_currentIndex],
        ),
      ),
    );
  }
}

// =============================================================================
// NEUMORPHISM TEXT THEMED WIDGET
// =============================================================================

/// Text widget optimized for neumorphism dark mode
class NeumorphismText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextDirection? textDirection;

  const NeumorphismText({
    super.key,
    required this.data,
    this.style,
    this.textAlign,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultStyle = style ?? const TextStyle(
      color: TfcColors.onSurface,
      fontSize: 14,
    );
    
    return Text(
      data,
      style: defaultStyle.copyWith(
        color: isDark ? NeumorphismColors.darkText : NeumorphismColors.lightText,
      ),
      textAlign: textAlign,
      textDirection: textDirection,
    );
  }
}

// =============================================================================
// NEUMORPHISM DIVIDER
// =============================================================================

/// A neumorphism-style divider line
class NeumorphismDivider extends StatelessWidget {
  final double thickness;
  final Color? color;
  final double spaceAbove;
  final double spaceBelow;

  const NeumorphismDivider({
    super.key,
    this.thickness = 1,
    this.color,
    this.spaceAbove = 8,
    this.spaceBelow = 8,
  });

  @override
  Widget build(BuildContext context) {
    final dividerColor = color ?? (Theme.of(context).brightness == Brightness.dark 
        ? NeumorphismColors.darkBorder 
        : NeumorphismColors.lightBorder);
    
    return Column(
      children: [
        SizedBox(height: spaceAbove),
        Container(
          height: thickness,
          width: double.infinity,
          color: dividerColor,
        ),
        SizedBox(height: spaceBelow),
      ],
    );
  }
}