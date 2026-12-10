import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/widgets.dart';

/// Hasil dari [ProofCameraPage].
sealed class ProofCameraResult {
  const ProofCameraResult();
}

/// Foto berhasil dipotret dengan kamera di dalam aplikasi.
class ProofCameraCaptured extends ProofCameraResult {
  const ProofCameraCaptured(this.path);
  final String path;
}

/// Kamera di dalam aplikasi tidak bisa dipakai (tidak ada kamera / plugin tidak tersedia):
/// pemanggil sebaiknya beralih ke kamera sistem (image_picker).
class ProofCameraUnavailable extends ProofCameraResult {
  const ProofCameraUnavailable();
}

/// Pengguna memilih membuka galeri dari layar kamera.
class ProofCameraUseGallery extends ProofCameraResult {
  const ProofCameraUseGallery();
}

/// Buka kamera perangkat langsung di dalam aplikasi untuk memotret bukti pengiriman.
Future<ProofCameraResult?> openProofCamera(BuildContext context, {String location = '', String donationId = ''}) {
  return Navigator.of(context).push<ProofCameraResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ProofCameraPage(location: location, donationId: donationId),
    ),
  );
}

/// Viewfinder kamera live (gaya kamera kurir) dengan cap waktu & lokasi,
/// tombol rana, lampu kilat, ganti kamera depan/belakang, dan layar tinjau.
class ProofCameraPage extends StatefulWidget {
  const ProofCameraPage({super.key, this.location = '', this.donationId = ''});

  final String location;
  final String donationId;

  @override
  State<ProofCameraPage> createState() => _ProofCameraPageState();
}

enum _CamState { loading, ready, denied, unavailable }

class _ProofCameraPageState extends State<ProofCameraPage> with WidgetsBindingObserver {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _cameraIndex = 0;
  _CamState _state = _CamState.loading;
  FlashMode _flash = FlashMode.off;
  bool _capturing = false;
  bool _grid = true;
  XFile? _shot;
  DateTime _now = DateTime.now();
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    // Lepaskan kamera saat aplikasi ke latar belakang, aktifkan lagi saat kembali.
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      c.dispose();
      if (mounted) setState(() => _state = _CamState.loading);
    } else if (state == AppLifecycleState.resumed) {
      _start(_cameras[_cameraIndex]);
    }
  }

  Future<void> _init() async {
    try {
      _cameras = await availableCameras();
    } catch (_) {
      _cameras = const [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
      setState(() => _state = _CamState.unavailable);
      return;
    }
    final back = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
    _cameraIndex = back >= 0 ? back : 0;
    await _start(_cameras[_cameraIndex]);
  }

  Future<void> _start(CameraDescription camera) async {
    final old = _controller;
    _controller = null;
    await old?.dispose();
    final c = CameraController(camera, ResolutionPreset.high, enableAudio: false);
    try {
      await c.initialize();
      try {
        await c.setFlashMode(_flash);
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      // Jam pada cap foto hanya berjalan saat kamera aktif.
      _clock ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
      setState(() {
        _controller = c;
        _state = _CamState.ready;
      });
    } on CameraException catch (e) {
      await c.dispose();
      if (!mounted) return;
      final denied = e.code.contains('AccessDenied') || e.code.contains('AccessRestricted');
      setState(() => _state = denied ? _CamState.denied : _CamState.unavailable);
    } catch (_) {
      await c.dispose();
      if (mounted) setState(() => _state = _CamState.unavailable);
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    setState(() => _state = _CamState.loading);
    await _start(_cameras[_cameraIndex]);
  }

  Future<void> _cycleFlash() async {
    final next = switch (_flash) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.always,
      _ => FlashMode.off,
    };
    try {
      await _controller?.setFlashMode(next);
      setState(() => _flash = next);
    } catch (_) {
      if (mounted) showShToast(context, 'Lampu kilat tidak tersedia di kamera ini.', ToastType.error);
    }
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _capturing || c.value.isTakingPicture) return;
    setState(() => _capturing = true);
    HapticFeedback.mediumImpact();
    try {
      final file = await c.takePicture();
      if (mounted) setState(() => _shot = file);
    } on CameraException catch (_) {
      if (mounted) showShToast(context, 'Gagal mengambil foto. Coba lagi.', ToastType.error);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  String get _stampTime {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final t = _now;
    return '${t.day} ${months[t.month - 1]} ${t.year}, ${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)} WIB';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: _shot != null ? _review(_shot!) : _viewfinder(),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- viewfinder

  Widget _viewfinder() {
    return Column(
      children: [
        _topBar(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: ColoredBox(color: const Color(0xFF111111), child: _previewArea()),
            ),
          ),
        ),
        _bottomControls(),
      ],
    );
  }

  Widget _topBar() {
    final flashIcon = switch (_flash) {
      FlashMode.auto => Icons.flash_auto_rounded,
      FlashMode.always => Icons.flash_on_rounded,
      _ => Icons.flash_off_rounded,
    };
    final ready = _state == _CamState.ready;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Tutup kamera',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: AppColors.white),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Foto Bukti Pengiriman', style: AppText.cardTitle.white),
                Text(
                  'Pastikan paket & lokasi terlihat jelas',
                  style: AppText.micro.copyWith(color: const Color(0xB3FFFFFF)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: _grid ? 'Sembunyikan garis bantu' : 'Tampilkan garis bantu',
            onPressed: () => setState(() => _grid = !_grid),
            icon: Icon(_grid ? Icons.grid_on_rounded : Icons.grid_off_rounded, color: AppColors.white),
          ),
          IconButton(
            tooltip: 'Lampu kilat',
            onPressed: ready ? _cycleFlash : null,
            icon: Icon(flashIcon, color: _flash == FlashMode.off ? AppColors.white : AppColors.orange500),
          ),
        ],
      ),
    );
  }

  Widget _previewArea() {
    switch (_state) {
      case _CamState.loading:
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppColors.white),
              const SizedBox(height: 12),
              Text('Menyiapkan kamera...', style: AppText.caption.white),
            ],
          ),
        );
      case _CamState.denied:
        return _message(
          icon: Icons.no_photography_outlined,
          title: 'Izin Kamera Ditolak',
          body: 'Aktifkan izin kamera untuk Shareasa di Pengaturan perangkat, lalu buka kamera lagi.',
          action: 'Coba Lagi',
          onAction: () {
            setState(() => _state = _CamState.loading);
            _init();
          },
        );
      case _CamState.unavailable:
        return _message(
          icon: Icons.videocam_off_outlined,
          title: 'Kamera Tidak Tersedia',
          body: 'Kamera di dalam aplikasi tidak bisa dibuka di perangkat ini. '
              'Gunakan aplikasi kamera bawaan atau pilih dari galeri.',
          action: 'Buka Kamera Bawaan',
          onAction: () => Navigator.of(context).pop(const ProofCameraUnavailable()),
        );
      case _CamState.ready:
        final c = _controller!;
        return Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: c.value.previewSize?.height ?? 300,
                height: c.value.previewSize?.width ?? 400,
                child: CameraPreview(c),
              ),
            ),
            if (_grid) const IgnorePointer(child: CustomPaint(painter: _GridPainter())),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.6, 1],
                    colors: [Color(0x00000000), Color(0x8C000000)],
                  ),
                ),
              ),
            ),
            Positioned(top: 12, left: 12, child: _liveBadge()),
            Positioned(left: 14, right: 14, bottom: 14, child: IgnorePointer(child: _stamp())),
            if (_capturing) const ColoredBox(color: Color(0x55FFFFFF)),
          ],
        );
    }
  }

  Widget _liveBadge() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xE6245B45),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.verified_rounded, size: 13, color: AppColors.white),
            const SizedBox(width: 4),
            Text('Kamera Shareasa', style: AppText.micro.w700.white),
          ],
        ),
      );

  Widget _stamp() {
    const shadow = [Shadow(color: Color(0xCC000000), blurRadius: 4, offset: Offset(0, 1))];
    final style = AppText.caption.copyWith(color: AppColors.white, shadows: shadow, height: 1.35);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_stampTime, style: style.copyWith(fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: AppText.tabular)),
        Text('JAWA TIMUR KOTA SURABAYA', style: style),
        if (widget.location.isNotEmpty)
          Text(widget.location.toUpperCase(), style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (widget.donationId.isNotEmpty) Text(widget.donationId, style: style.copyWith(fontSize: 11)),
      ],
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String body,
    required String action,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: const Color(0xB3FFFFFF)),
            const SizedBox(height: 12),
            Text(title, style: AppText.section.white, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(body, style: AppText.caption.copyWith(color: const Color(0xB3FFFFFF)), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ShButton(label: action, variant: ShButtonVariant.accent, small: true, onPressed: onAction),
          ],
        ),
      ),
    );
  }

  Widget _bottomControls() {
    final ready = _state == _CamState.ready;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _RoundAction(
            icon: Icons.photo_library_rounded,
            label: 'Galeri',
            onTap: () => Navigator.of(context).pop(const ProofCameraUseGallery()),
          ),
          Semantics(
            button: true,
            label: 'Ambil foto',
            child: GestureDetector(
              onTap: ready ? _capture : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 76,
                height: 76,
                padding: EdgeInsets.all(_capturing ? 10 : 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ready ? AppColors.white : const Color(0x66FFFFFF), width: 4),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ready ? AppColors.white : const Color(0x66FFFFFF),
                  ),
                  child: _capturing
                      ? const Padding(
                          padding: EdgeInsets.all(18),
                          child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.forest700),
                        )
                      : const Icon(Icons.photo_camera_rounded, color: AppColors.forest700, size: 28),
                ),
              ),
            ),
          ),
          _RoundAction(
            icon: Icons.cameraswitch_rounded,
            label: 'Putar',
            onTap: ready && _cameras.length > 1 ? _switchCamera : null,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- tinjau hasil

  Widget _review(XFile shot) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Ulangi',
                onPressed: () => setState(() => _shot = null),
                icon: const Icon(Icons.arrow_back_rounded, color: AppColors.white),
              ),
              Expanded(child: Text('Tinjau Foto', style: AppText.cardTitle.white)),
              const StatusBadge('Siap Dipakai', tone: BadgeTone.success),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FoodImage(shot.path, fit: BoxFit.cover, background: const Color(0xFF111111)),
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.6, 1],
                          colors: [Color(0x00000000), Color(0x8C000000)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: 14, right: 14, bottom: 14, child: _stamp()),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: ShButton(
                  label: 'Ulangi',
                  icon: Icons.refresh_rounded,
                  variant: ShButtonVariant.outline,
                  block: true,
                  onPressed: () => setState(() => _shot = null),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ShButton(
                  label: 'Gunakan Foto',
                  icon: Icons.check_rounded,
                  block: true,
                  onPressed: () => Navigator.of(context).pop(ProofCameraCaptured(shot.path)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: const Color(0x26FFFFFF),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 50, height: 50, child: Icon(icon, color: AppColors.white, size: 24)),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: AppText.micro.white),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x40FFFFFF)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}
