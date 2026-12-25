import 'package:flutter/material.dart';

class AppColors {
  static const Color oceanBlue = Color(0xFF0875E1);

  /// Readable blue for text on [aquaPale].
  static const Color oceanBlueDark = Color(0xFF0560BC);
  static const Color aqua = Color(0xFF20B8F5);
  static const Color aquaLight = Color(0xFFBDEBFF);
  static const Color aquaPale = Color(0xFFDDF4FF);
  static const Color aquaOverlay = Color(0x3320B8F5);
  static const Color deepNavy = Color(0xFF142C56);

  static const Color white = Color(0xFFFFFFFF);
  static const Color graySecondary = Color(0xB3142C56);
  static const Color grayLine = Color(0xFFDFE7F0);
  static const Color grayBg = Color(0xFFF6F8FC);

  static const Color success = Color(0xFF15803D);
  static const Color successDark = Color(0xFF14532D);
  static const Color successLight = Color(0xFF86EFAC);
  static const Color successPale = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFB45309);
  static const Color warningDark = Color(0xFF854D0E);
  static const Color warningPale = Color(0xFFFFF7D6);
  static const Color error = Color(0xFFB42318);
  static const Color errorPale = Color(0xFFFEE4E2);
  static const Color info = oceanBlue;

  /// Shop signs and awnings while the shop is closed.
  static const Color shopClosed = Color(0xFF64748F);

  static const Color listingSale = oceanBlue;
  static const Color listingExchange = Color(0xFF5B21B6);
  static const Color listingExchangePale = Color(0xFFF3E8FF);
  static const Color listingDonate = Color(0xFF064E3B);
}

/// The only text sizes in the app.
class AppFont {
  /// Tags, badges and map labels. Nothing goes below this.
  static const double tiny = 12;

  /// Second lines next to a stronger one.
  static const double small = 13;
  static const double body = 14;

  /// Row titles, prices in lists and buttons.
  static const double strong = 16;

  /// Section headings and screen titles.
  static const double heading = 19;

  /// The name of the person, shop or product a screen is about.
  static const double title = 23;

  /// One number or price that carries a screen.
  static const double figure = 30;
}

/// The only corner radii in the app.
class AppRadius {
  /// Tags and small thumbnails.
  static const double small = 8;

  /// Buttons, chips' neighbours, fields and tiles.
  static const double medium = 14;

  /// Photos, cards and maps.
  static const double large = 18;

  /// Sheets and the big panel a screen opens with.
  static const double sheet = 26;
}

class AppTheme {
  static const _font = 'Anuphan';

  /// Text on something the member picked (navy) or could pick (white).
  static const Color _onChoice = WidgetStateColor.fromMap({
    WidgetState.selected: AppColors.white,
    WidgetState.any: AppColors.deepNavy,
  });

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: AppColors.oceanBlue,
      onPrimary: AppColors.white,
      secondary: AppColors.aqua,
      onSecondary: AppColors.deepNavy,
      tertiary: AppColors.listingExchange,
      onTertiary: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.deepNavy,
      surfaceContainerHighest: AppColors.grayBg,
      outline: AppColors.grayLine,
      error: AppColors.error,
      onError: AppColors.white,
    );

    return ThemeData(
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          ...const PageTransitionsTheme().builders,
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      useMaterial3: true,
      colorScheme: colorScheme,
      primaryColor: AppColors.oceanBlue,
      scaffoldBackgroundColor: AppColors.white,
      fontFamily: _font,
      textTheme: Typography.material2021().black.apply(
        fontFamily: _font,
        bodyColor: AppColors.deepNavy,
        displayColor: AppColors.deepNavy,
      ),
      iconTheme: const IconThemeData(color: AppColors.deepNavy),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.deepNavy),
        titleTextStyle: TextStyle(
          fontFamily: _font,
          color: AppColors.deepNavy,
          fontSize: AppFont.heading,
          fontWeight: FontWeight.bold,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.oceanBlue,
          foregroundColor: AppColors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: AppFont.strong,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.oceanBlue,
          foregroundColor: AppColors.white,
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: AppFont.strong,
            fontWeight: FontWeight.bold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.oceanBlue,
          side: const BorderSide(color: AppColors.oceanBlue, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.medium),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: AppFont.strong,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.oceanBlue,
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: AppFont.body,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.grayBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: const BorderSide(color: AppColors.grayLine, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: const BorderSide(color: AppColors.oceanBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
        hintStyle: const TextStyle(
          fontFamily: _font,
          color: AppColors.graySecondary,
          fontSize: AppFont.body,
        ),
        floatingLabelStyle: const TextStyle(
          fontFamily: _font,
          color: AppColors.oceanBlue,
        ),
        prefixIconColor: AppColors.deepNavy,
        suffixIconColor: AppColors.deepNavy,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.grayBg,
        selectedColor: AppColors.deepNavy,
        labelStyle: const TextStyle(
          fontFamily: _font,
          fontSize: AppFont.body,
          fontWeight: FontWeight.w500,
          color: _onChoice,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: _font,
          fontSize: AppFont.body,
          fontWeight: FontWeight.w500,
          color: _onChoice,
        ),
        showCheckmark: false,
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: const WidgetStateProperty<Color>.fromMap({
            WidgetState.selected: AppColors.deepNavy,
            WidgetState.any: AppColors.white,
          }),
          foregroundColor: const WidgetStateProperty<Color>.fromMap({
            WidgetState.selected: AppColors.white,
            WidgetState.any: AppColors.deepNavy,
          }),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.grayLine),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: _font,
              fontSize: AppFont.body,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.aqua,
        inactiveTrackColor: AppColors.aquaPale,
        thumbColor: AppColors.oceanBlue,
        overlayColor: AppColors.aquaOverlay,
        valueIndicatorColor: AppColors.deepNavy,
        valueIndicatorTextStyle: TextStyle(
          fontFamily: _font,
          color: AppColors.white,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.deepNavy
              : AppColors.graySecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.aqua
              : AppColors.grayLine;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.aqua
              : AppColors.white;
        }),
        checkColor: WidgetStateProperty.all(AppColors.deepNavy),
        side: const BorderSide(color: AppColors.graySecondary),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.oceanBlue,
        unselectedLabelColor: AppColors.graySecondary,
        indicatorColor: AppColors.aqua,
        dividerColor: AppColors.grayLine,
        labelStyle: TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.bold,
          fontSize: AppFont.body,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.aquaPale,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.oceanBlue
                : AppColors.graySecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontFamily: _font,
            color: states.contains(WidgetState.selected)
                ? AppColors.oceanBlue
                : AppColors.graySecondary,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.bold
                : FontWeight.normal,
          );
        }),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.white,
        selectedItemColor: AppColors.oceanBlue,
        unselectedItemColor: AppColors.graySecondary,
        selectedLabelStyle: TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.bold,
        ),
        type: BottomNavigationBarType.fixed,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.deepNavy,
        contentTextStyle: TextStyle(
          fontFamily: _font,
          color: AppColors.white,
          fontSize: AppFont.body,
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.white,
        titleTextStyle: TextStyle(
          fontFamily: _font,
          color: AppColors.deepNavy,
          fontSize: AppFont.heading,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: TextStyle(
          fontFamily: _font,
          color: AppColors.deepNavy,
          fontSize: AppFont.body,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.white,
        modalBackgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 1.5,
        shadowColor: AppColors.deepNavy.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.medium),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.grayLine,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.oceanBlue,
        linearTrackColor: AppColors.aquaPale,
        circularTrackColor: AppColors.aquaPale,
      ),
    );
  }
}
