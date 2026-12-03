import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/widgets.dart';

/// Layar "data tidak ditemukan" yang dipakai semua halaman detail.
class NotFoundScaffold extends StatelessWidget {
  const NotFoundScaffold({
    super.key,
    required this.title,
    required this.heading,
    required this.message,
    this.actionLabel,
    this.actionRoute,
    this.icon = Icons.error_outline_rounded,
  });

  final String title;
  final String heading;
  final String message;
  final String? actionLabel;
  final String? actionRoute;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: title),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: StateBox(
          icon: icon,
          variant: StateVariant.error,
          title: heading,
          message: message,
          actionLabel: actionLabel,
          onAction: actionRoute == null ? null : () => context.go(actionRoute!),
        ),
      ),
    );
  }
}
