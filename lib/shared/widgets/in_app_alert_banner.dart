import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/widgets.dart';
import '../state/in_app_alerts.dart';

/// Membungkus seluruh aplikasi dan menampilkan pop-up notifikasi (heads-up) di atas
/// layar saat ada order baru atau pesan chat baru. Ketuk untuk membuka, geser ke atas
/// atau tunggu beberapa detik untuk menutup.
class InAppAlertHost extends ConsumerStatefulWidget {
  const InAppAlertHost({super.key, required this.child, required this.onOpenRoute});

  final Widget child;
  final void Function(String route) onOpenRoute;

  @override
  ConsumerState<InAppAlertHost> createState() => _InAppAlertHostState();
}

class _InAppAlertHostState extends ConsumerState<InAppAlertHost> {
  static const _visibleFor = Duration(seconds: 5);
  Timer? _timer;
  InAppAlert? _shown;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(InAppAlert alert) {
    _timer?.cancel();
    _timer = Timer(_visibleFor, () => ref.read(inAppAlertProvider.notifier).dismiss(alert.id));
  }

  void _open(InAppAlert alert) {
    ref.read(inAppAlertProvider.notifier).dismiss(alert.id);
    final route = alert.route;
    if (route != null && route.isNotEmpty) widget.onOpenRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<InAppAlert?>(inAppAlertProvider, (_, next) {
      if (next == null) {
        _timer?.cancel();
        return;
      }
      HapticFeedback.lightImpact();
      _schedule(next);
    });
    final alert = ref.watch(inAppAlertProvider);
    if (alert != null) _shown = alert;
    final shown = _shown;

    return Stack(
      children: [
        widget.child,
        if (shown != null)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: AnimatedSlide(
                    offset: alert == null ? const Offset(0, -1.6) : Offset.zero,
                    duration: const Duration(milliseconds: 280),
                    curve: alert == null ? Curves.easeInCubic : Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: alert == null ? 0 : 1,
                      duration: const Duration(milliseconds: 220),
                      child: IgnorePointer(
                        ignoring: alert == null,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: Dismissible(
                            key: ValueKey(shown.id),
                            direction: DismissDirection.up,
                            onDismissed: (_) {
                              ref.read(inAppAlertProvider.notifier).dismiss(shown.id);
                              setState(() => _shown = null);
                            },
                            child: _AlertCard(
                              alert: shown,
                              onTap: () => _open(shown),
                              onClose: () => ref.read(inAppAlertProvider.notifier).dismiss(shown.id),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onTap, required this.onClose});

  final InAppAlert alert;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg, accent) = switch (alert.kind) {
      InAppAlertKind.order => (
          Icons.receipt_long_rounded,
          AppColors.orange100,
          AppColors.orange600,
          AppColors.orange500,
        ),
      InAppAlertKind.chat => (
          Icons.chat_bubble_rounded,
          AppColors.sage100,
          AppColors.forest700,
          AppColors.forest700,
        ),
      InAppAlertKind.info => (
          Icons.notifications_active_rounded,
          AppColors.infoBg,
          AppColors.info,
          AppColors.info,
        ),
    };
    return Semantics(
      liveRegion: true,
      label: '${alert.label ?? ''} ${alert.title}. ${alert.body}',
      child: Material(
        color: AppColors.white,
        elevation: 0,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.lg,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 5,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppRadius.lg)),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconBox(icon: icon, bg: bg, fg: fg, size: 40, iconSize: 20, radius: 12),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (alert.label != null)
                                  Text(
                                    alert.label!,
                                    style: AppText.micro.w800.copyWith(color: fg, letterSpacing: 0.6),
                                  ),
                                Text(
                                  alert.title,
                                  style: AppText.bodySm.w700,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  alert.body,
                                  style: AppText.caption,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (alert.route != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    alert.kind == InAppAlertKind.chat
                                        ? 'Ketuk untuk membalas'
                                        : alert.kind == InAppAlertKind.order
                                            ? 'Ketuk untuk lihat pesanan'
                                            : 'Ketuk untuk lihat detail',
                                    style: AppText.micro.w700.copyWith(color: fg),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          // Tanpa tooltip: host berada di atas Navigator sehingga belum ada Overlay.
                          Semantics(
                            button: true,
                            label: 'Tutup notifikasi',
                            child: IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: onClose,
                              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
