import 'package:flutter/material.dart';
import '../theme.dart';

/// Neumorphism color palette for Midnight Aurora theme
class NeumorphismColors {
  // Dark neumorphism colors matching Midnight Aurora (#0D1321, #14B8A6, #38BDF8)
  static const Color darkBackground = Color(0xFF0D1321);
  static const Color darkSurface = Color(0xFF14B8A6);
  static const Color darkAccent = Color(0xFF38BDF8);
  
  // Neumorphism shadow colors
  static const Color neuShadowLight = Color(0x1A000000); // 10% black
  static const Color neuShadowMedium = Color(0x2E000000); // 18% black
  static const Color neuShadowDark = Color(0x4C000000); // 30% black
  
  // Highlight and shadow for neumorphism effect
  static const Color neuHighlight = Color(0x15FFFFFF);
  static const Color neuShadow = Color(0x32000000);
}

/// Helper for neumorphism raised decoration
class _neuRaisedDecoration {
  static BoxDecoration get raised => BoxDecoration(
        color: TfcColors.surfaceDim,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: NeumorphismColors.neuShadowLight,
            blurRadius: 8,
            offset: const Offset(4, 4),
          ),
          BoxShadow(
            color: NeumorphismColors.neuShadowDark,
            blurRadius: 8,
            offset: const Offset(-4, -4),
          ),
        ],
      );
}

/// Helper for neumorphism pressed decoration
class _neuPressedDecoration {
  static BoxDecoration get pressed => BoxDecoration(
        color: TfcColors.surfaceDim,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: NeumorphismColors.neuShadowMedium,
            blurRadius: 4,
            offset: const Offset(2, 2),
          ),
          BoxShadow(
            color: NeumorphismColors.neuShadowDark,
            blurRadius: 4,
            offset: const Offset(-2, -2),
          ),
        ],
      );
}

/// Neumorphism Card widget
class NeumorphismCard extends StatelessWidget {
  final Widget child;
  final double? borderRadius;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final BoxShadow? shadow;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;

  const NeumorphismCard({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.color,
    this.padding,
    this.shadow,
    this.onTap,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? TfcColors.surfaceDim;
    final decoration = BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(borderRadius ?? 16),
      boxShadow: shadow ?? const [
        BoxShadow(
          color Color(0x32000000),
          blurRadius: 8,
          offset: Offset(4, 4),
        ),
        BoxShadow(
          color Color(0x15FFFFFF),
          blurRadius: 8,
          offset: Offset(-4, -4),
        ),
      ],
    );

    if (onTap != null) {
      return InkWell(
        borderRadius: BorderRadius.circular(borderRadius ?? 16),
        onTap: onTap,
        child: Container(
          margin: margin,
          decoration: decoration,
          child: child,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: decoration,
      child: child,
    );
  }
}

/// Neumorphism Button widget
class NeumorphismButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final double? borderRadius;
  final Color? color;
  final Color? textColor;
  final double? width;
  final double? height;
  final bool elevated;

  const NeumorphismButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.borderRadius = 16,
    this.color,
    this.textColor,
    this.width,
    this.height = 50,
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    final buttonColor = color ?? NeumorphismColors.darkSurface;
    final textColorVal = textColor ?? Colors.white;
    
    return SizedBox(
      width: width,
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: buttonColor,
          foregroundColor: textColorVal,
          elevation: elevated ? 8 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius ?? 16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: textColorVal,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

/// Neumorphism Text widget
class NeumorphismText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final Color? color;
  final TextAlign? textAlign;

  const NeumorphismText({
    super.key,
    required this.text,
    this.style,
    this.color,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? TfcColors.onSurface;
    return Text(
      text,
      textAlign: textAlign,
      style: style?.copyWith(color: textColor),
    );
  }
}

/// Neumorphism Divider widget
class NeumorphismDivider extends StatelessWidget {
  final Color? color;
  final double thickness;
  final double space;
  final double indent;
  final double endIndent;

  const NeumorphismDivider({
    super.key,
    this.color,
    this.thickness = 1,
    this.space = 16,
    this.indent = 8,
    this.endIndent = 8,
  });

  @override
  Widget build(BuildContext context) {
    final dividerColor = color ?? NeumorphismColors.neuShadowMedium;
    return Column(
      children [
        SizedBox(height: space),
        Container(
          width: double.infinity,
          height: thickness,
          color: dividerColor,
        ),
        SizedBox(height: space),
      ],
    );
  }
}

/// Swipable Client Sections widget for mobile/desktop navigation
class SwipableClientSections extends ConsumerWidget {
  final PageController? controller;
  final int itemCount;
  final ValueChanged<int>? onPageChanged;
  final Widget Function(int) builder;
  final bool mobileView; // true for swipe, false for scroll + jump chips
  final double? itemExtent;
  final bool scrollDirectionHorizontal;

  const SwipableClientSections({
    super.key,
    this.controller,
    required this.itemCount,
    this.onPageChanged,
    required this.builder,
    this.mobileView = true,
    this.itemExtent,
    this.scrollDirectionHorizontal = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    if (mobileView || !scrollDirectionHorizontal) {
      // Mobile: PageView with swipe gestures
      return PageView.builder(
        controller: controller,
        itemCount: itemCount,
        onPageChanged: onPageChanged,
        itemBuilder: (context, index) => Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.all(8.0),
            child: Builder(builder: (context) => builder(index)),
          ),
        ),
        scrollDirection: scrollDirectionHorizontal ? Axis.horizontal : Axis.vertical,
      );
    } else {
      // Desktop: Horizontal scroll with jump chips
      return Column(
        children: [
          // Jump chips for section selection
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(itemCount, (index) => _BuildJumpChip(
                index: index,
                total: itemCount,
                onSelect: () {
                  // Jump to section
                  controller?.jumpToPage(index);
                },
              )),
            ),
          ),
          const SizedBox(height: 16),
          // Content area with horizontal scroll
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(itemCount, (index) => Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: builder(index),
                )),
              ),
            ),
          ),
        ],
      );
    }
  }
}

/// Jump chip for desktop section navigation
class _BuildJumpChip extends StatelessWidget {
  final int index;
  final int total;
  final VoidCallback onSelect;

  const _BuildJumpChip({
    required this.index,
    required this.total,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = index == 0; // Simplified selection state
    final color = isSelected ? NeumorphismColors.darkSurface : TfcColors.surfaceDim;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: FilterChip(
        label: Text('${index + 1}'),
        selected: isSelected,
        selectedColor: color,
        backgroundColor: TfcColors.surfaceDim,
        side: BorderSide(color: isSelected ? NeumorphismColors.darkAccent : Colors.transparent),
        onSelected: (_) => onSelect(),
      ),
    );
  }
}