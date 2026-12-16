import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/widgets.dart';
import '../pages/proof_camera_page.dart';

/// Asal foto bukti pengiriman yang dipilih UMKM.
enum ProofPhotoSource { camera, gallery, sample, existing }

/// Kotak unggah banyak foto bukti pengiriman (hingga [maxPhotos] foto):
/// ambil langsung dari **kamera** atau pilih banyak sekaligus dari **galeri**.
///
/// Tombol Kamera membuka viewfinder kamera perangkat di dalam aplikasi ([ProofCameraPage]);
/// bila kamera in-app tidak tersedia, beralih ke aplikasi kamera bawaan (image_picker).
///
/// Foto hasil kamera/galeri disimpan sebagai path lokal (atau URL `blob:` di web);
/// [SupabaseRepository.completeOrderWithProof] mengunggah semuanya ke bucket `proof-photos`.
class ProofPhotoPicker extends StatefulWidget {
  const ProofPhotoPicker({
    super.key,
    required this.photos,
    required this.onChanged,
    required this.samplePhoto,
    this.location = '',
    this.donationId = '',
    this.errorText,
    this.maxPhotos = 8,
  });

  /// Daftar path/URL foto saat ini (kosong = belum ada foto).
  final List<String> photos;
  final void Function(List<String> photos, ProofPhotoSource? source) onChanged;

  /// Ilustrasi contoh untuk mode demo / perangkat tanpa kamera.
  final String samplePhoto;

  /// Lokasi penyerahan (ditampilkan sebagai pratinjau cap foto).
  final String location;
  final String donationId;
  final String? errorText;
  final int maxPhotos;

  @override
  State<ProofPhotoPicker> createState() => _ProofPhotoPickerState();
}

class _ProofPhotoPickerState extends State<ProofPhotoPicker> {
  bool _busy = false;
  int _selectedIndex = 0;
  final Map<String, ProofPhotoSource> _sources = {};

  @override
  void initState() {
    super.initState();
    for (final p in widget.photos) {
      _sources.putIfAbsent(p, () => ProofPhotoSource.existing);
    }
  }

  @override
  void didUpdateWidget(covariant ProofPhotoPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final p in widget.photos) {
      _sources.putIfAbsent(p, () => ProofPhotoSource.existing);
    }
    if (widget.photos.isEmpty) {
      _selectedIndex = 0;
    } else if (_selectedIndex >= widget.photos.length) {
      _selectedIndex = widget.photos.length - 1;
    }
  }

  int get _remaining => (widget.maxPhotos - widget.photos.length).clamp(0, widget.maxPhotos);

  void _emitAdd(List<String> added, ProofPhotoSource source, {int? replaceAt}) {
    final cleaned = <String>[];
    for (final raw in added) {
      final p = raw.trim();
      if (p.isNotEmpty) cleaned.add(p);
    }
    if (cleaned.isEmpty) return;

    final next = List<String>.of(widget.photos);
    if (replaceAt != null && replaceAt >= 0 && replaceAt < next.length) {
      final replacement = cleaned.first;
      _sources[replacement] = source;
      next[replaceAt] = replacement;
      setState(() => _selectedIndex = replaceAt);
      widget.onChanged(next, source);
      return;
    }

    var inserted = 0;
    var trimmed = false;
    for (final p in cleaned) {
      if (next.length >= widget.maxPhotos) {
        trimmed = true;
        break;
      }
      if (!next.contains(p)) {
        next.add(p);
        _sources[p] = source;
        inserted++;
      }
    }
    if (trimmed && mounted) {
      showShToast(context, 'Maksimal ${widget.maxPhotos} foto bukti dapat diunggah.', ToastType.warning);
    }
    if (inserted > 0) {
      setState(() => _selectedIndex = next.length - 1);
      widget.onChanged(next, source);
    } else if (next.isNotEmpty && cleaned.isNotEmpty) {
      final idx = next.indexOf(cleaned.first);
      if (idx >= 0) setState(() => _selectedIndex = idx);
    }
  }

  /// Kamera live di dalam aplikasi; jatuh ke kamera sistem bila tidak tersedia.
  Future<void> _openCamera({int? replaceAt}) async {
    if (replaceAt == null && _remaining <= 0) {
      showShToast(context, 'Maksimal ${widget.maxPhotos} foto bukti.', ToastType.warning);
      return;
    }
    final result = await openProofCamera(context, location: widget.location, donationId: widget.donationId);
    if (!mounted) return;
    switch (result) {
      case ProofCameraCaptured(:final path):
        _emitAdd([path], ProofPhotoSource.camera, replaceAt: replaceAt);
      case ProofCameraUseGallery():
        await _pickGallery(replaceAt: replaceAt);
      case ProofCameraUnavailable():
        await _pickSingle(ImageSource.camera, replaceAt: replaceAt);
      case null:
        break;
    }
  }

  Future<void> _pickGallery({int? replaceAt}) async {
    if (replaceAt != null) {
      await _pickSingle(ImageSource.gallery, replaceAt: replaceAt);
      return;
    }
    if (_remaining <= 0) {
      showShToast(context, 'Maksimal ${widget.maxPhotos} foto bukti.', ToastType.warning);
      return;
    }
    final picker = ImagePicker();
    var supported = true;
    try {
      supported = picker.supportsImageSource(ImageSource.gallery);
    } catch (_) {}
    if (!supported) {
      if (mounted) {
        showShToast(context, 'Galeri tidak tersedia di perangkat ini.', ToastType.error);
      }
      return;
    }
    setState(() => _busy = true);
    try {
      List<XFile> files;
      try {
        files = await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80);
      } on UnimplementedError {
        final single = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
        files = single == null ? const [] : [single];
      }
      if (files.isEmpty || !mounted) return;
      _emitAdd([for (final f in files) f.path], ProofPhotoSource.gallery);
    } on PlatformException catch (e) {
      if (!mounted) return;
      final denied = e.code.contains('access_denied') || e.code.contains('permission');
      showShToast(
        context,
        denied ? 'Izin galeri ditolak. Aktifkan di Pengaturan perangkat.' : 'Tidak dapat membuka galeri.',
        ToastType.error,
      );
    } catch (_) {
      if (mounted) showShToast(context, 'Tidak dapat membuka galeri.', ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickSingle(ImageSource source, {int? replaceAt}) async {
    final picker = ImagePicker();
    var supported = true;
    try {
      supported = picker.supportsImageSource(source);
    } catch (_) {}
    if (!supported) {
      if (mounted) {
        showShToast(
          context,
          source == ImageSource.camera
              ? 'Kamera tidak tersedia di perangkat ini. Silakan pilih dari Galeri.'
              : 'Galeri tidak tersedia di perangkat ini.',
          ToastType.error,
        );
      }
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
      _emitAdd([file.path], from, replaceAt: replaceAt);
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

  void _useSample() => _emitAdd([widget.samplePhoto], ProofPhotoSource.sample);

  void _removeAt(int index) {
    if (index < 0 || index >= widget.photos.length) return;
    final next = List<String>.of(widget.photos)..removeAt(index);
    setState(() {
      if (next.isEmpty) {
        _selectedIndex = 0;
      } else if (_selectedIndex >= next.length) {
        _selectedIndex = next.length - 1;
      }
    });
    final remainingSource = next.isEmpty ? null : _sources[next[_selectedIndex]];
    widget.onChanged(next, remainingSource);
  }

  void _showAddOrReplaceSheet({int? replaceAt}) {
    final isReplace = replaceAt != null;
    showShSheet<void>(
      context,
      title: isReplace ? 'Ganti Foto Bukti' : 'Tambah Foto Bukti',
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
            option(
              Icons.photo_camera_outlined,
              'Ambil dari Kamera',
              'Foto langsung di lokasi penyerahan',
              () => _openCamera(replaceAt: replaceAt),
            ),
            option(
              Icons.photo_library_outlined,
              isReplace ? 'Pilih dari Galeri' : 'Pilih Banyak dari Galeri',
              isReplace ? 'Gunakan foto lain dari galeri' : 'Pilih satu atau beberapa foto sekaligus',
              () => _pickGallery(replaceAt: replaceAt),
            ),
            if (isReplace)
              option(
                Icons.delete_outline_rounded,
                'Hapus Foto Ini',
                'Keluarkan foto dari daftar bukti',
                () => _removeAt(replaceAt),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null;
    final hasPhotos = widget.photos.isNotEmpty;
    final safeIndex = hasPhotos ? _selectedIndex.clamp(0, widget.photos.length - 1) : 0;
    final activeSource = hasPhotos ? _sources[widget.photos[safeIndex]] : null;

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
            if (hasPhotos)
              StatusBadge(
                '${widget.photos.length}/${widget.maxPhotos} Foto Siap',
                tone: BadgeTone.success,
              ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: !hasPhotos ? _emptyBox(hasError) : _preview(safeIndex, activeSource),
        ),
        if (hasPhotos) ...[
          const SizedBox(height: 10),
          _thumbnailStrip(safeIndex),
        ],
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
                subtitle: hasPhotos ? 'Tambah foto' : 'Foto langsung',
                active: activeSource == ProofPhotoSource.camera,
                onTap: _busy ? null : () => _openCamera(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SourceTile(
                icon: Icons.photo_library_rounded,
                title: 'Galeri',
                subtitle: hasPhotos ? 'Tambah banyak' : 'Pilih multi-foto',
                active: activeSource == ProofPhotoSource.gallery,
                onTap: _busy ? null : () => _pickGallery(),
              ),
            ),
          ],
        ),
        if (!hasPhotos)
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
        onTap: _busy ? null : () => _openCamera(),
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
                          'Bisa unggah hingga ${widget.maxPhotos} foto (kemasan, pengiriman & penyerahan)',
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

  Widget _preview(int index, ProofPhotoSource? source) {
    final photo = widget.photos[index];
    final label = switch (source) {
      ProofPhotoSource.camera => ('Dari Kamera', Icons.photo_camera_rounded),
      ProofPhotoSource.gallery => ('Dari Galeri', Icons.photo_library_rounded),
      ProofPhotoSource.sample => ('Foto Contoh', Icons.image_outlined),
      _ => ('Foto Tersimpan', Icons.cloud_done_outlined),
    };
    const shadow = [Shadow(color: Color(0xCC000000), blurRadius: 4, offset: Offset(0, 1))];
    final stamp = AppText.micro.copyWith(color: AppColors.white, shadows: shadow, height: 1.35);
    return ClipRRect(
      key: ValueKey('$index-$photo'),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: () => _showAddOrReplaceSheet(replaceAt: index),
              child: FoodImage(photo, background: AppColors.cream50),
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
              child: Wrap(
                spacing: 6,
                children: [
                  Container(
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
                  if (index == 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xE6EA580C),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text('Foto Utama', style: AppText.micro.w700.white),
                    ),
                ],
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: IconButton(
                tooltip: 'Hapus foto',
                onPressed: () => _removeAt(index),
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
                    Text(
                      'Foto ${index + 1}/${widget.photos.length} · Cap waktu & GPS otomatis',
                      style: stamp.copyWith(fontWeight: FontWeight.w700),
                    ),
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
                  onTap: () => _showAddOrReplaceSheet(replaceAt: index),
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

  Widget _thumbnailStrip(int activeIndex) {
    return SizedBox(
      height: 68,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < widget.photos.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _selectedIndex = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 68,
                      height: 68,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: i == activeIndex ? AppColors.forest700 : AppColors.border,
                          width: i == activeIndex ? 2.5 : 1,
                        ),
                      ),
                      child: FoodImage(
                        widget.photos[i],
                        radius: 8,
                        background: AppColors.cream50,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: GestureDetector(
                      onTap: () => _removeAt(i),
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: Color(0xB80F172A),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, size: 12, color: AppColors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (widget.photos.length < widget.maxPhotos)
            GestureDetector(
              onTap: _busy ? null : () => _showAddOrReplaceSheet(),
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.sage50,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.sage200),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_photo_alternate_outlined, size: 22, color: AppColors.forest700),
                    const SizedBox(height: 2),
                    Text('Tambah', style: AppText.micro.w700.forest),
                  ],
                ),
              ),
            ),
        ],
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
