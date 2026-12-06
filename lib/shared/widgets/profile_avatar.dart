import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/widgets/widgets.dart';
import '../../features/auth/state/auth_controller.dart';

/// Avatar profil: foto (Supabase Storage `profile-pictures` / file lokal) atau avatar default (inisial nama).
/// Bila [editable], diketuk untuk ganti/hapus foto.
class ProfileAvatar extends ConsumerStatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.initials,
    this.imageUrl,
    this.size = 60,
    this.editable = false,
    this.backgroundColor = AppColors.orange500,
    this.foregroundColor = AppColors.brown900,
    this.radius,
  });

  final String initials;
  final String? imageUrl;
  final double size;
  final bool editable;
  final Color backgroundColor;
  final Color foregroundColor;
  final double? radius;

  @override
  ConsumerState<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends ConsumerState<ProfileAvatar> {
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 80);
    } catch (_) {
      if (mounted) showShToast(context, 'Tidak dapat membuka kamera/galeri.', ToastType.error);
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).changeAvatar(file);
      if (mounted) showShToast(context, 'Foto profil diperbarui.', ToastType.success);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider.notifier).removeAvatar();
      if (mounted) showShToast(context, 'Foto profil dihapus.', ToastType.success);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _options() {
    final hasPhoto = widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty;
    showShSheet<void>(
      context,
      title: 'Foto Profil',
      builder: (ctx) {
        Widget option(IconData icon, String title, VoidCallback onTap) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OptionCard(
                selected: false,
                leading: IconBox(icon: icon),
                title: title,
                onTap: () {
                  Navigator.of(ctx).pop();
                  onTap();
                },
              ),
            );
        return Column(
          children: [
            option(Icons.photo_camera_outlined, 'Ambil dari Kamera', () => _pick(ImageSource.camera)),
            option(Icons.photo_library_outlined, 'Pilih dari Galeri', () => _pick(ImageSource.gallery)),
            if (hasPhoto) option(Icons.delete_outline_rounded, 'Hapus Foto', _remove),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final radius = widget.radius ?? size / 3;
    final rawUrl = widget.imageUrl?.trim();
    final hasPhoto = rawUrl != null && rawUrl.isNotEmpty;
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: widget.backgroundColor, borderRadius: BorderRadius.circular(radius)),
      child: Text(
        widget.initials,
        style: AppText.title.w800.copyWith(
          color: widget.foregroundColor,
          fontSize: (size * 0.36).clamp(12, 24).toDouble(),
        ),
      ),
    );
    final avatar = !hasPhoto
        ? initials
        : FoodImage(rawUrl, width: size, height: size, radius: radius, background: widget.backgroundColor);

    final badgePad = widget.editable ? 6.0 : 0.0;
    return Semantics(
      button: widget.editable,
      label: widget.editable ? 'Ubah foto profil' : 'Foto profil',
      child: GestureDetector(
        onTap: widget.editable && !_busy ? _options : null,
        child: SizedBox(
          width: size + badgePad,
          height: size + badgePad,
          child: Stack(
            children: [
              avatar,
              if (_busy)
                Positioned.fill(
                  right: badgePad,
                  bottom: badgePad,
                  child: Container(
                    decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(radius)),
                    alignment: Alignment.center,
                    child: const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.white),
                    ),
                  ),
                ),
              if (widget.editable)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                      boxShadow: AppShadows.xs,
                    ),
                    child: const Icon(Icons.photo_camera_rounded, size: 14, color: AppColors.forest700),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
