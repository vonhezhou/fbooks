import 'package:flutter/material.dart';

ThemeData buildFbooksTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF55645A),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFFB7C9BB) : const Color(0xFF55645A),
        onPrimary: dark ? const Color(0xFF233329) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF39443C)
            : const Color(0xFFE1E8E1),
        onPrimaryContainer: dark
            ? const Color(0xFFE1E8E1)
            : const Color(0xFF29372D),
        surfaceContainerLow: dark
            ? const Color(0xFF2D2D2D)
            : const Color(0xFFF0EFEB),
        surfaceContainerHighest: dark
            ? const Color(0xFF393939)
            : const Color(0xFFE8E7E2),
        surface: dark ? const Color(0xFF242424) : const Color(0xFFFAF9F6),
        onSurface: dark ? const Color(0xFFE7E5E0) : const Color(0xFF242424),
        onSurfaceVariant: dark
            ? const Color(0xFFB9B8B3)
            : const Color(0xFF686963),
        outline: dark ? const Color(0xFF8B8D86) : const Color(0xFF81837C),
        outlineVariant: dark
            ? const Color(0xFF686963)
            : const Color(0xFFB9B8B3),
      );
  final base = ThemeData(colorScheme: colorScheme, useMaterial3: true);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide.none,
  );
  return base.copyWith(
    scaffoldBackgroundColor: colorScheme.surface,
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontSize: 22,
        height: 1.334,
        fontWeight: FontWeight.w600,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontSize: 22,
        height: 1.334,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .45),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    cardTheme: CardThemeData(
      color: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: colorScheme.surfaceContainerLow,
      hintStyle: TextStyle(color: colorScheme.onSurface.withValues(alpha: .42)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8.5),
      prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 40),
      suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.onSurface.withValues(alpha: 0.12),
      thickness: 1,
      space: 1,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearMinHeight: 4,
      color: colorScheme.primary,
      linearTrackColor: dark
          ? colorScheme.primaryContainer
          : const Color(0xFFDFE4DC),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colorScheme.primary,
      foregroundColor: colorScheme.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
        ),
      ),
    ),
  );
}
