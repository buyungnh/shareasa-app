import 'package:flutter/material.dart';

/// Token warna Shareasa — disalin dari `css/variables.css` prototipe.
abstract final class AppColors {
  // Brand forest & sage
  static const forest950 = Color(0xFF0F2B20);
  static const forest900 = Color(0xFF163B2C);
  static const forest800 = Color(0xFF1D4B38);
  static const forest700 = Color(0xFF245B45);
  static const forest600 = Color(0xFF2F7459);
  static const sage500 = Color(0xFF41946F);
  static const sage400 = Color(0xFF78A889);
  static const sage200 = Color(0xFFC8E2D2);
  static const sage100 = Color(0xFFE9F4EE);
  static const sage50 = Color(0xFFF4FAF6);

  // Cream & white
  static const cream200 = Color(0xFFEBE4D3);
  static const cream100 = Color(0xFFF5F1E7);
  static const cream50 = Color(0xFFFAF8F3);
  static const white = Color(0xFFFFFFFF);

  // Orange accent
  static const orange600 = Color(0xFFD28B37);
  static const orange500 = Color(0xFFE9A85B);
  static const orange100 = Color(0xFFFDF3E5);

  // Brown ink
  static const brown900 = Color(0xFF493A30);
  static const brown700 = Color(0xFF635246);
  static const brown600 = Color(0xFF7B6B60);
  static const brown400 = Color(0xFFA5978D);
  static const brown200 = Color(0xFFDFD7CE);
  static const brown100 = Color(0xFFEFEAE4);

  // Pastel quick-action tiles
  static const tileRose = Color(0xFFFBE6E8);
  static const tileAmber = Color(0xFFFDF1DF);
  static const tileMint = Color(0xFFE5F4EC);
  static const tileSky = Color(0xFFE6F1FB);

  // Semantic
  static const success = Color(0xFF2A8C5E);
  static const successBg = Color(0xFFE6F5ED);
  static const warning = Color(0xFFC97D24);
  static const warningBg = Color(0xFFFDF3E5);
  static const error = Color(0xFFC94040);
  static const errorBg = Color(0xFFFDECEC);
  static const info = Color(0xFF25689E);
  static const infoBg = Color(0xFFE9F3FC);

  // Surfaces & text aliases
  static const bgApp = Color(0xFFF8F9F7);
  static const bgPage = cream100;
  static const surface = white;
  static const surfaceSoft = cream50;
  static const textPrimary = brown900;
  static const textSecondary = brown600;
  static const textMuted = brown400;
  static const border = Color(0xFFEAE5DC);
  static const borderStrong = Color(0xFFD6CEC2);
  static const chatStream = Color(0xFFF4F6F3);
  static const liveMap = Color(0xFFE6EFE9);

  static const heroGradient = LinearGradient(
    begin: Alignment(-0.6, -1),
    end: Alignment(0.6, 1),
    colors: [forest900, forest700],
  );
  static const impactGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [sage500, forest700],
  );
  static const bannerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5BA882), Color(0xFF3E8E69)],
  );
  static const proofGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [forest700, sage500],
  );
  static const progressGradient = LinearGradient(colors: [forest700, sage500]);
}

/// Radius, spacing & bayangan dari `variables.css`.
abstract final class AppRadius {
  static const xs = 6.0;
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 18.0;
  static const xl = 24.0;
  static const pill = 999.0;
}

abstract final class AppShadows {
  static const xs = [BoxShadow(color: Color(0x0D245B45), blurRadius: 2, offset: Offset(0, 1))];
  static const sm = [BoxShadow(color: Color(0x12245B45), blurRadius: 12, offset: Offset(0, 4))];
  static const md = [BoxShadow(color: Color(0x1C163B2C), blurRadius: 24, offset: Offset(0, 8))];
  static const lg = [BoxShadow(color: Color(0x29163B2C), blurRadius: 40, offset: Offset(0, 16))];
  static const nav = [BoxShadow(color: Color(0x14163B2C), blurRadius: 20, offset: Offset(0, -4))];
}
