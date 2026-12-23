import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'app_skin_style.dart';
import 'app_theme.dart';
import 'bookcase.dart';
import 'skin.dart';

/// A bookcase: walnut planks, books on shelves, brass and leather, in a
/// serif. No frosted surfaces and small radii, so it reads as carved.
class BookshelfSkin extends Skin {
  const BookshelfSkin();

  @override
  SkinId get id => SkinId.bookshelf;

  @override
  ThemeData buildTheme([ThemeVariant variant = ThemeVariant.dark]) {
    // a bookcase is walnut by day and deeper by night, so ink on it is
    // always cream
    final wall = switch (variant) {
      ThemeVariant.light => Bookcase.wallLight,
      ThemeVariant.black => Bookcase.wallBlack,
      _ => Bookcase.wallDark,
    };
    const board = Color(0xFF2A170B);
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: Bookcase.brassDark,
          brightness: Brightness.dark,
        ).copyWith(
          primary: Bookcase.brassLight,
          onPrimary: Bookcase.onBrass,
          surface: wall,
          onSurface: Bookcase.onWall,
          onSurfaceVariant: Bookcase.onWallSecondary,
          // sheets, menus and dialogs
          surfaceContainerLow: board,
          surfaceContainer: board,
          surfaceContainerHigh: board,
          surfaceContainerHighest: Color.alphaBlend(
            Colors.black.withValues(alpha: 0.28),
            wall,
          ),
          secondaryContainer: Bookcase.brassDark,
          onSecondaryContainer: Bookcase.onBrass,
        );
    final brassButton = ButtonStyle(
      backgroundBuilder: (context, states, child) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: states.contains(WidgetState.disabled)
              ? null
              : Bookcase.brass,
        ),
        child: child,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? Bookcase.onWallSecondary
            : Bookcase.onBrass,
      ),
      shape: WidgetStateProperty.resolveWith(
        (states) => RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
          side: states.contains(WidgetState.disabled)
              ? BorderSide.none
              : const BorderSide(color: Bookcase.brassEdge),
        ),
      ),
      // raised off the page
      elevation: const WidgetStatePropertyAll(4),
      shadowColor: const WidgetStatePropertyAll(Colors.black),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      // the device's own serif; a licensed one can replace it later
      fontFamily: 'Georgia',
      fontFamilyFallback: const ['serif'],
      // see-through, so the planks painted behind each page show
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: wall,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: BookcaseTransitions(
              wall,
              platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
                  ? const CupertinoPageTransitionsBuilder()
                  : const ZoomPageTransitionsBuilder(),
            ),
        },
      ),
      extensions: const [
        AppSpacing(),
        AppRadii(sm: 4, md: 6, lg: 10),
        AppSkinStyle(
          useFrostedSurfaces: false,
          blurSigma: 0,
          coverStyle: CoverStyle.bookSpine,
        ),
      ],
      // a thick wooden board with a brass rail
      appBarTheme: const AppBarTheme(
        backgroundColor: board,
        foregroundColor: Bookcase.onWall,
        elevation: 4,
        shape: Border(bottom: BorderSide(color: Bookcase.brassDark, width: 5)),
      ),
      // stitched leather
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Bookcase.leather,
        indicatorColor: Bookcase.brassLight,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? Bookcase.onBrass
                : Bookcase.onLeather,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            color: states.contains(WidgetState.selected)
                ? const Color(0xFFFFD58A)
                : Bookcase.onLeather,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: brassButton),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Bookcase.brassLight,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerHighest,
        elevation: variant == ThemeVariant.black ? 0 : 3,
        shadowColor: Colors.black.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF8A6437)),
    );
  }
}
