import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_text.dart';

export 'app_colors.dart';
export 'app_text.dart';

class AppTheme {
  // Alias lama — masih dipakai halaman sebelum desain ulang.
  static const Color primary = AppColors.forest700;
  static const Color background = AppColors.cream100;
  static const Color darkBrown = AppColors.brown900;
  static const Color green = AppColors.sage500;

  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.forest700,
      primary: AppColors.forest700,
      onPrimary: AppColors.white,
      secondary: AppColors.orange500,
      onSecondary: AppColors.brown900,
      surface: AppColors.white,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppText.family,
      scaffoldBackgroundColor: AppColors.bgApp,
      splashFactory: InkRipple.splashFactory,
      textTheme: TextTheme(
        headlineSmall: AppText.display,
        titleLarge: AppText.title,
        titleMedium: AppText.section,
        titleSmall: AppText.cardTitle,
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.bodySm,
        labelLarge: AppText.body.w700,
        labelMedium: AppText.label,
        labelSmall: AppText.micro,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.section,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.forest900,
        contentTextStyle: AppText.bodySm.w600.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.forest700),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.forest700 : null,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.forest700),
    );
  }
}
