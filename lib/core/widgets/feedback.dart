import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'buttons.dart';

enum ToastType { normal, success, warning, error }

/// `Toast.show` — snackbar mengambang 2,8 detik.
void showShToast(BuildContext context, String message, [ToastType type = ToastType.normal]) {
  final (bg, icon) = switch (type) {
    ToastType.normal => (AppColors.forest900, Icons.info_outline_rounded),
    ToastType.success => (AppColors.forest700, Icons.check_circle_outline_rounded),
    ToastType.warning => (AppColors.warning, Icons.error_outline_rounded),
    ToastType.error => (AppColors.error, Icons.error_outline_rounded),
  };
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: bg,
        duration: const Duration(milliseconds: 2800),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        content: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: AppText.bodySm.w600.white)),
          ],
        ),
      ),
    );
}

/// `Modal.confirm` — dialog tengah dengan tombol Batal / Konfirmasi.
Future<bool> showShConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Ya, Lanjutkan',
  String cancelLabel = 'Batal',
  bool danger = false,
}) async {
  final res = await showShModal<bool>(
    context,
    title: title,
    body: Text(message, style: AppText.body.secondary),
    actionsBuilder: (ctx) => [
      Expanded(
        child: ShButton(
          label: cancelLabel,
          variant: ShButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ShButton(
          label: confirmLabel,
          variant: danger ? ShButtonVariant.danger : ShButtonVariant.primary,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ),
    ],
  );
  return res ?? false;
}

/// `Modal.open` — dialog tengah dengan judul, tombol tutup & isi bebas.
Future<T?> showShModal<T>(
  BuildContext context, {
  required String title,
  required Widget body,
  List<Widget> Function(BuildContext ctx)? actionsBuilder,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: const Color(0x8F0F2B20),
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.82),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ModalHeader(title: title),
              const SizedBox(height: 12),
              Flexible(child: SingleChildScrollView(child: body)),
              if (actionsBuilder != null) ...[
                const SizedBox(height: 20),
                Row(children: actionsBuilder(ctx)),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Bottom sheet dengan handle (`.modal-card--sheet`).
Future<T?> showShSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext ctx) builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    barrierColor: const Color(0x8F0F2B20),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.borderStrong,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                _ModalHeader(title: title),
                const SizedBox(height: 12),
                Flexible(child: SingleChildScrollView(child: builder(ctx))),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ModalHeader extends StatelessWidget {
  const _ModalHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: AppText.section)),
        ShIconButton(
          icon: Icons.close_rounded,
          tooltip: 'Tutup',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
