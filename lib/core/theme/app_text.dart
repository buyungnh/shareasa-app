import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Skala tipografi dari `css/typography.css` (font: Plus Jakarta Sans).
abstract final class AppText {
  static const family = 'PlusJakartaSans';

  static const _base = TextStyle(
    fontFamily: family,
    color: AppColors.textPrimary,
    letterSpacing: 0,
  );

  /// Display / Hero — 24px / 800
  static final display = _base.copyWith(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: -0.48,
  );

  /// Screen title — 20px / 700
  static final title = _base.copyWith(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.35,
    letterSpacing: -0.3,
  );

  /// Section header — 17px / 700
  static final section = _base.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.35,
    letterSpacing: -0.25,
  );

  /// Card title — 15px / 700
  static final cardTitle = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.35,
    letterSpacing: -0.2,
  );

  /// Body — 14px / 400
  static final body = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.5);

  /// Body small — 13px / 400
  static final bodySm = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w400, height: 1.5);

  /// Caption — 12px / 400, warna sekunder
  static final caption = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.35,
    color: AppColors.textSecondary,
  );

  /// Micro / nav / badge — 11px / 600
  static final micro = _base.copyWith(fontSize: 11, fontWeight: FontWeight.w600, height: 1.2);

  /// Label form — 12px / 700
  static final label = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w700);

  /// Angka tabular untuk Rupiah, porsi & kode pengambilan.
  static const tabular = [FontFeature.tabularFigures()];
}

extension TextStyleX on TextStyle {
  TextStyle get w600 => copyWith(fontWeight: FontWeight.w600);
  TextStyle get w700 => copyWith(fontWeight: FontWeight.w700);
  TextStyle get w800 => copyWith(fontWeight: FontWeight.w800);
  TextStyle get num => copyWith(fontFeatures: AppText.tabular);
  TextStyle get muted => copyWith(color: AppColors.textMuted);
  TextStyle get secondary => copyWith(color: AppColors.textSecondary);
  TextStyle get white => copyWith(color: AppColors.white);
  TextStyle get forest => copyWith(color: AppColors.forest700);
  TextStyle get sage => copyWith(color: AppColors.sage500);
  TextStyle get orange => copyWith(color: AppColors.orange600);
  TextStyle get error => copyWith(color: AppColors.error);
  TextStyle get success => copyWith(color: AppColors.success);
  TextStyle withColor(Color c) => copyWith(color: c);
}
