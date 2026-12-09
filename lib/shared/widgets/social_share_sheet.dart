import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/widgets.dart';
import '../state/app_store.dart';

/// Sheet berbagi konten ke media sosial (WhatsApp, X, Facebook, atau Salin Tautan).
Future<void> showSocialShareSheet(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String description,
  String shareUrl = 'https://shareasa.id',
}) async {
  ref.read(appStoreProvider.notifier).trackEvent('share', pagePath: shareUrl);
  final fullText = '$title — $description\n$shareUrl';

  Future<void> launchShare(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        await Clipboard.setData(ClipboardData(text: fullText));
        if (context.mounted) showShToast(context, 'Teks berbagi disalin ke papan klip.', ToastType.normal);
      }
    }
  }

  await showShSheet<void>(
    context,
    title: 'Bagikan ke Media Sosial',
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShCard(
          soft: true,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.bodySm.w700),
              const SizedBox(height: 4),
              Text(description, style: AppText.caption),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _ShareTile(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                color: const Color(0xFF16A34A),
                onTap: () {
                  Navigator.of(ctx).pop();
                  launchShare(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(fullText)}'));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ShareTile(
                icon: Icons.alternate_email_rounded,
                label: 'X / Twitter',
                color: const Color(0xFF0F172A),
                onTap: () {
                  Navigator.of(ctx).pop();
                  launchShare(Uri.parse(
                    'https://twitter.com/intent/tweet?text=${Uri.encodeComponent('$title — $description')}&url=${Uri.encodeComponent(shareUrl)}',
                  ));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ShareTile(
                icon: Icons.public_rounded,
                label: 'Facebook',
                color: const Color(0xFF1D4ED8),
                onTap: () {
                  Navigator.of(ctx).pop();
                  launchShare(Uri.parse('https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(shareUrl)}'));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ShButton(
          label: 'Salin Teks & Tautan',
          icon: Icons.copy_rounded,
          variant: ShButtonVariant.secondary,
          block: true,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: fullText));
            if (ctx.mounted) Navigator.of(ctx).pop();
            if (context.mounted) showShToast(context, 'Tautan & ringkasan disalin!', ToastType.success);
          },
        ),
      ],
    ),
  );
}

class _ShareTile extends StatelessWidget {
  const _ShareTile({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cream50,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 6),
              Text(label, style: AppText.micro.w700, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
