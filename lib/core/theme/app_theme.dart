import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';

class AppTheme {
  // Enterprise-Tech Dark Intelligence Command-Center palette
  static const Color bgVoid = Color(0xFF0A0C10);
  static const Color bgSurface = Color(0xFF11151C);
  static const Color bgGlass = Color(0xCC161B24);
  static const Color bgElevated = Color(0xFF1A202B);
  static const Color hairline = Color(0xFF262E3D);

  static const Color textPrimary = Color(0xFFE8EDF5);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Semantic zone & heritage colors
  static const Color zoneRed = Color(0xFFFF3B3B);
  static const Color zoneAmber = Color(0xFFFFB020);
  static const Color zoneTeal = Color(0xFF22D3A6);
  static const Color zoneSlate = Color(0xFF64748B);
  static const Color archivalGold = Color(0xFFC9A227);

  // Backward-compatible aliases
  static const Color slate = textSecondary;
  static const Color indigo = zoneTeal;
  static const Color terracotta = zoneAmber;
  static const Color verdigris = zoneTeal;
  static const Color ochre = archivalGold;
  static const Color zoneOrange = zoneAmber;
  static const Color zoneGreen = zoneTeal;
  static const Color zoneGrey = zoneSlate;
  static const Color parchment = bgSurface;

  static Color forZone(RiskZone zone) => switch (zone) {
        RiskZone.red => zoneRed,
        RiskZone.orange => zoneAmber,
        RiskZone.green => zoneTeal,
        RiskZone.grey => zoneSlate,
      };

  static const TextStyle monoStyle = TextStyle(
    fontFamily: 'JetBrainsMono',
    letterSpacing: -0.2,
  );

  static const TextStyle storySerifStyle = TextStyle(
    fontFamily: 'Newsreader',
    height: 1.5,
  );

  static ThemeData dark({bool highContrast = false}) {
    final bg = highContrast ? Colors.black : bgVoid;
    final surface = highContrast ? const Color(0xFF0A0D12) : bgSurface;
    final border = highContrast ? const Color(0xFF64748B) : hairline;

    final scheme = ColorScheme.dark(
      primary: zoneTeal,
      secondary: archivalGold,
      tertiary: zoneAmber,
      error: zoneRed,
      surface: surface,
      onSurface: textPrimary,
      onPrimary: bgVoid,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Inter',
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: border, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: bgElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: bgElevated,
        side: BorderSide(color: border, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: const TextStyle(color: textPrimary, fontSize: 11),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgVoid,
        labelStyle: const TextStyle(color: textSecondary, fontSize: 13),
        hintStyle: const TextStyle(color: textMuted, fontSize: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: zoneTeal, width: 1.4),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: zoneTeal.withValues(alpha: 0.16),
        selectedIconTheme: const IconThemeData(color: zoneTeal),
        unselectedIconTheme: const IconThemeData(color: textSecondary),
        selectedLabelTextStyle: const TextStyle(
          color: zoneTeal,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: const TextStyle(
          color: textSecondary,
          fontSize: 11,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: zoneTeal.withValues(alpha: 0.16),
      ),
    );
  }
}

/// Hairline glass panel container used across the command-center UI.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.glowColor,
    this.borderRadius = 12,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? glowColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.bgGlass,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: glowColor?.withValues(alpha: 0.45) ?? AppTheme.hairline,
          width: 1,
        ),
        boxShadow: glowColor == null
            ? null
            : [
                BoxShadow(
                  color: glowColor!.withValues(alpha: 0.14),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}

/// Mandatory provenance pill: every metric/memory is explicitly tagged `REAL` or `DEMO SCENARIO`.
class DataOriginTag extends StatelessWidget {
  const DataOriginTag({
    super.key,
    required this.isDemoScenario,
    this.compact = false,
  });

  final bool isDemoScenario;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = isDemoScenario ? AppTheme.zoneAmber : AppTheme.zoneTeal;
    final label = isDemoScenario ? 'DEMO SCENARIO' : 'REAL';
    return Semantics(
      label: isDemoScenario ? 'Demo scenario data' : 'Real verified data',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 8,
          vertical: compact ? 2 : 3,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.5), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: compact ? 9 : 10,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}
