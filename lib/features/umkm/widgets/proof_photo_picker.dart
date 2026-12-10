import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/widgets.dart';
import '../pages/proof_camera_page.dart';

/// Asal foto bukti pengiriman yang dipilih UMKM.
enum ProofPhotoSource { camera, gallery, sample, existing }

/// Kotak unggah foto bukti pengiriman: ambil langsung dari **kamera** atau pilih dari **galeri**.
///
/// Tombol Kamera membuka viewfinder kamera perangkat di dalam aplikasi ([ProofCameraPage]);
/// bila kamera in-app tidak tersedia, beralih ke aplikasi kamera bawaan (image_picker).
///
/// Foto hasil kamera/galeri disimpan sebagai path lokal (atau URL `blob:` di web);
/// [SupabaseRepository.completeOrderWithProof] mengunggahnya ke bucket `proof-photos`.
class ProofPhotoPicker extends StatefulWidget {
  const ProofPhotoPicker({
    super.key,
    required this.photo,
    required this.onChanged,
    required this.samplePhoto,
    this.location = '',
    this.donationId = '',
    this.errorText,
  });

  /// Path/URL foto saat ini; `null` = belum ada foto.
  final String? photo;
  final void Function(String? photo, ProofPhotoSource? source) onChanged;

  /// Ilustrasi contoh untuk mode demo / perangkat tanpa kamera.
  final String samplePhoto;

  /// Lokasi penyerahan (ditampilkan sebagai pratinjau cap foto).
  final String location;
  final String donationId;
  final String? errorText;

  @override
  State<ProofPhotoPicker> createState() => _ProofPhotoPickerState();
}

class _ProofPhotoPickerState extends State<ProofPhotoPicker> {
  bool _busy = false;
  ProofPhotoSource? _source;

  @override
  void initState() {
    super.initState();
    if (widget.photo != null) _source = ProofPhotoSource.existing;
  }

  /// Kamera live di dalam aplikasi; jatuh ke kamera sistem bila tidak tersedia.
  Future<void> _openCamera() async {
    final result = await openProofCamera(context, location: widget.location, donationId: widget.donationId);
    if (!mounted) return;
    switch (result) {
      case ProofCameraCaptured(:final path):
        setState(() => _source = ProofPhotoSource.camera);
        widget.onChanged(path, ProofPhotoSource.camera);
      case ProofCameraUseGallery():
        await _pick(ImageSource.gallery);
      case ProofCameraUnavailable():
        await _pick(ImageSource.camera);
      case null:
        break;
    }
  }

  Future<void> _pick(ImageSource source) async {
    final picker = ImagePicker();
    var supported = true;
    try {
      supported = picker.supportsImageSource(source);
    } catch (_) {}
    if (!supported) {
      showShToast(
        context,
        source == ImageSource.camera
            ? 'Kamera tidak tersedia di perangkat ini. Silakan pilih dari Galeri.'
            : 'Galeri tidak tersedia di perangkat ini.',
        ToastType.error,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (file == null || !mounted) return;
      final from = source == ImageSource.camera ? ProofPhotoSource.camera : ProofPhotoSource.gallery;
      setState(() => _source = from);
      widget.onChanged(file.path, from);
    } on PlatformException catch (e) {
      if (!mounted) return;
      final denied = e.code.contains('access_denied') || e.code.contains('permission');
      final what = source == ImageSource.camera ? 'kamera' : 'galeri';
      showShToast(
        context,
        denied ? 'Izin $what ditolak. Aktifkan di Pengaturan perangkat.' : 'Tidak dapat membuka $what.',
        ToastType.error,
      );
    } catch (_) {
      if (mounted) showShToast(context, 'Tidak dapat membuka kamera/galeri.', ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useSample() {
    setState(() => _source = ProofPhotoSource.sample);
    widget.onChanged(widget.samplePhoto, ProofPhotoSource.sample);
  }

  void _remove() {
    setState(() => _source = null);
    widget.onChanged(null, null);
  }

  void _replaceOptions() {
    showShSheet<void>(
      context,
      title: 'Ganti Foto Bukti',
      builder: (ctx) {
        Widget option(IconData icon, String title, String subtitle, VoidCallback onTap) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OptionCard(
                selected: false,
                leading: IconBox(icon: icon),
                title: title,
                subtitle: subtitle,
                onTap: () {
                  Navigator.of(ctx).pop();
                  onTap();
                },
              ),
            );
        return Column(
          children: [
            option(Icons.photo_camera_outlined, 'Ambil dari Kamera', 'Foto langsung di lokasi penyerahan', _openCamera),
            option(Icons.photo_library_outlined, 'Pilih dari Galeri', 'Gunakan foto yang sudah diambil',
                () => _pick(ImageSource.gallery)),
            option(Icons.delete_outline_rounded, 'Hapus Foto', 'Kosongkan foto bukti', _remove),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'Foto Bukti Pengiriman',
                  style: AppText.bodySm.w700,
                  children: [TextSpan(text: ' *', style: AppText.bodySm.w700.error)],
                ),
              ),
            ),
            if (widget.photo != null) const StatusBadge('Siap Diunggah', tone: BadgeTone.success),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: widget.photo == null ? _emptyBox(hasError) : _preview(),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Text(widget.errorText!, style: AppText.micro.error),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SourceTile(
                icon: Icons.photo_camera_rounded,
                title: 'Kamera',
                subtitle: 'Foto langsung',
                active: _source == ProofPhotoSource.camera,
                onTap: _busy ? null : _openCamera,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SourceTile(
                icon: Icons.photo_library_rounded,
                title: 'Galeri',
                subtitle: 'Pilih foto',
                active: _source == ProofPhotoSource.gallery,
                onTap: _busy ? null : () => _pick(ImageSource.gallery),
              ),
            ),
          ],
        ),
        if (widget.photo == null)
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: _busy ? null : _useSample,
              icon: const Icon(Icons.image_outlined, size: 16),
              label: const Text('Tidak ada kamera? Pakai foto contoh'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                textStyle: AppText.caption.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _emptyBox(bool hasError) {
    return Material(
      key: const ValueKey('empty'),
      color: hasError ? AppColors.errorBg : AppColors.sage50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: hasError ? AppColors.error : AppColors.sage200, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : _openCamera,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Center(
            child: _busy
                ? const CircularProgressIndicator()
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const IconBox(
                          icon: Icons.add_a_photo_outlined,
                          bg: AppColors.white,
                          fg: AppColors.forest700,
                          size: 52,
                          iconSize: 26,
                          radius: 16,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Ambil Foto Bukti Pengiriman',
                          style: AppText.bodySm.w700.forest,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Foto paket di lokasi tujuan atau saat diterima penerima',
                          style: AppText.micro.muted,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final label = switch (_source) {
      ProofPhotoSource.camera => ('Dari Kamera', Icons.photo_camera_rounded),
      ProofPhotoSource.gallery => ('Dari Galeri', Icons.photo_library_rounded),
      ProofPhotoSource.sample => ('Foto Contoh', Icons.image_outlined),
      _ => ('Foto Tersimpan', Icons.cloud_done_outlined),
    };
    const shadow = [Shadow(color: Color(0xCC000000), blurRadius: 4, offset: Offset(0, 1))];
    final stamp = AppText.micro.copyWith(color: AppColors.white, shadows: shadow, height: 1.35);
    return ClipRRect(
      key: ValueKey(widget.photo),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: _replaceOptions,
              child: FoodImage(widget.photo!, background: AppColors.cream50),
            ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.55, 1],
                    colors: [Color(0x00000000), Color(0x99000000)],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xE6163B2C),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(label.$2, size: 13, color: AppColors.white),
                    const SizedBox(width: 5),
                    Text(label.$1, style: AppText.micro.w700.white),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: IconButton(
                tooltip: 'Hapus foto',
                onPressed: _remove,
                style: IconButton.styleFrom(backgroundColor: const Color(0x8C000000)),
                icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.white),
              ),
            ),
            Positioned(
              left: 12,
              right: 110,
              bottom: 12,
              child: IgnorePointer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Cap waktu & GPS ditambahkan otomatis', style: stamp.copyWith(fontWeight: FontWeight.w700)),
                    if (widget.location.isNotEmpty)
                      Text(
                        widget.location.toUpperCase(),
                        style: stamp,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Material(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  onTap: _replaceOptions,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.autorenew_rounded, size: 15, color: AppColors.forest700),
                        const SizedBox(width: 4),
                        Text('Ganti', style: AppText.micro.w800.forest),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_busy)
              const ColoredBox(
                color: Color(0x66000000),
                child: Center(child: CircularProgressIndicator(color: AppColors.white)),
              ),
          ],
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.sage50 : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: active ? AppColors.forest700 : AppColors.border, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              IconBox(icon: icon, size: 36, iconSize: 19, radius: 11),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.bodySm.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(subtitle, style: AppText.micro.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
