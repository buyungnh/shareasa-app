import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/models/models.dart';

/// Data bukti pengiriman (foto kurir/relawan saat donasi tiba di titik penerima).
///
/// Disusun dari [Donation.proof] + [Donation.liveTracking] sehingga contoh data
/// (mock seed), simulasi "Update Lokasi", maupun unggahan UMKM tampil seragam.
class DeliveryProofInfo {
  const DeliveryProofInfo({
    required this.donation,
    required this.proof,
    required this.deliveredAt,
    required this.location,
    required this.courier,
    required this.destination,
    this.gps,
  });

  factory DeliveryProofInfo.of(Donation d) {
    final proof = d.proof ??
        DonationProof(
          photo: d.isFidyah ? 'assets/images/food/proof_fidyah.svg' : 'assets/images/food/proof_handover.svg',
          receivedBy: d.hasBeneficiary ? d.beneficiaryName : 'Koordinator Penerima Manfaat',
          deliveredAt: d.liveTracking?.lastUpdated ?? d.createdAt,
          location: d.liveTracking?.destinationLabel ?? d.umkmName,
          note: '${d.portions} porsi telah diserahkan kepada penerima manfaat.',
          verifiedCode: 'VER-${d.id.substring(d.id.length - 3)}',
        );
    final live = d.liveTracking;
    String? gps = _dmsFromText(live?.coords ?? '');
    if (gps == null) {
      final target = SurabayaDirectory.recipientById(d.targetRecipientId);
      if (target != null) gps = _dms(target.lat, target.lng);
    }
    return DeliveryProofInfo(
      donation: d,
      proof: proof,
      deliveredAt: proof.deliveredAt,
      location: proof.location,
      courier: live?.courierName ?? d.umkmName,
      destination: live?.destinationLabel ?? proof.location,
      gps: gps,
    );
  }

  final Donation donation;
  final DonationProof proof;
  final String deliveredAt;
  final String location;
  final String courier;
  final String destination;

  /// Koordinat format derajat-menit-detik, mis. `7°15'59.4000"S 112°44'2.0400"E`.
  final String? gps;

  String get heroTag => 'delivery-proof-${donation.id}';

  /// "19 Nov 2026, 13:15 WIB" → "19 Nov 2026".
  String get arrivedDate {
    final comma = deliveredAt.indexOf(',');
    return comma > 0 ? deliveredAt.substring(0, comma) : deliveredAt;
  }

  static String? _dmsFromText(String coords) {
    final parts = coords.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    return _dms(lat, lng);
  }

  static String _dms(double lat, double lng) => '${_one(lat, 'N', 'S')} ${_one(lng, 'E', 'W')}';

  static String _one(double v, String pos, String neg) {
    final hemi = v >= 0 ? pos : neg;
    final abs = v.abs();
    final deg = abs.floor();
    final minFull = (abs - deg) * 60;
    final min = minFull.floor();
    final sec = (minFull - min) * 60;
    return "$deg°$min'${sec.toStringAsFixed(4)}\"$hemi";
  }
}

/// Buka galeri bukti pengiriman layar penuh (foto penyerahan + label paket).
Future<void> showDeliveryProofViewer(
  BuildContext context,
  Donation donation, {
  int initialIndex = 0,
  VoidCallback? onOpenReceipt,
}) {
  final info = DeliveryProofInfo.of(donation);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => _DeliveryProofViewer(
        info: info,
        initialIndex: initialIndex,
        onOpenReceipt: onOpenReceipt,
      ),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
}

// ---------------------------------------------------------------------------
// Kartu & tautan di halaman Live Tracking
// ---------------------------------------------------------------------------

/// Kartu "Donasi tiba" + stepper 3 tahap + thumbnail bukti (gaya halaman lacak kurir).
class DeliveryProofCard extends StatelessWidget {
  const DeliveryProofCard({super.key, required this.donation, this.onOpenReceipt});

  final Donation donation;
  final VoidCallback? onOpenReceipt;

  @override
  Widget build(BuildContext context) {
    final info = DeliveryProofInfo.of(donation);
    void open([int index = 0]) =>
        showDeliveryProofViewer(context, donation, initialIndex: index, onOpenReceipt: onOpenReceipt);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.sm,
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            donation.isFidyah ? 'Fidyah tersalurkan pada ${info.arrivedDate}' : 'Donasi tiba pada ${info.arrivedDate}',
            style: AppText.section.forest,
          ),
          const SizedBox(height: 14),
          const _ArrivalStepper(),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          InkWell(
            onTap: open,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ProofThumb(info: info, size: 72, hero: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_rounded, size: 15, color: AppColors.success),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Bukti Pengiriman',
                                    style: AppText.micro.w700.success,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (info.proof.allPhotos.length > 1) ...[
                                  const SizedBox(width: 6),
                                  StatusBadge('${info.proof.allPhotos.length} Foto', tone: BadgeTone.forest),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              info.proof.verifiedCode,
                              style: AppText.micro.muted.num,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tiba di ${info.destination}. Diterima oleh ${info.proof.receivedBy}.',
                        style: AppText.bodySm.w600.withColor(AppColors.textPrimary),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(info.deliveredAt, style: AppText.micro.muted.num),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ShButton(
                  label: 'Lihat Bukti Pengiriman',
                  icon: Icons.photo_library_outlined,
                  small: true,
                  block: true,
                  onPressed: open,
                ),
              ),
              const SizedBox(width: 8),
              ShIconButton(
                icon: Icons.receipt_long_outlined,
                style: ShIconButtonStyle.soft,
                iconSize: 18,
                tooltip: 'Label Paket',
                onTap: () => open(info.proof.allPhotos.length),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArrivalStepper extends StatelessWidget {
  const _ArrivalStepper();

  @override
  Widget build(BuildContext context) {
    const labels = ['Disiapkan UMKM', 'Menuju Penerima', 'Tiba & Diterima'];
    Widget dot(bool last) => last
        ? Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(color: AppColors.forest700, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 16, color: AppColors.white),
          )
        : Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(color: AppColors.forest700, shape: BoxShape.circle),
          );
    Widget bar() => Expanded(
          child: Container(
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: AppColors.sage200,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        );
    return Column(
      children: [
        SizedBox(
          height: 26,
          child: Row(
            children: [
              const SizedBox(width: 36),
              dot(false),
              bar(),
              dot(false),
              bar(),
              dot(true),
              const SizedBox(width: 30),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: i == labels.length - 1 ? AppText.micro.w700.forest : AppText.micro.secondary,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Thumbnail foto bukti di pojok peta (bisa diketuk).
class DeliveryProofMapChip extends StatelessWidget {
  const DeliveryProofMapChip({super.key, required this.donation, this.onOpenReceipt});

  final Donation donation;
  final VoidCallback? onOpenReceipt;

  @override
  Widget build(BuildContext context) {
    final info = DeliveryProofInfo.of(donation);
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.md),
      elevation: 3,
      shadowColor: const Color(0x40163B2C),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => showDeliveryProofViewer(context, donation, onOpenReceipt: onOpenReceipt),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ProofThumb(info: info, size: 40, radius: 10),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bukti Foto', style: AppText.micro.w800.forest),
                  Text('Ketuk untuk buka', style: AppText.micro.muted.copyWith(fontSize: 9)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tautan "Lihat Bukti Pengiriman" di bawah langkah terakhir linimasa.
class DeliveryProofLink extends StatelessWidget {
  const DeliveryProofLink({super.key, required this.donation, this.onOpenReceipt});

  final Donation donation;
  final VoidCallback? onOpenReceipt;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xs),
        onTap: () => showDeliveryProofViewer(context, donation, onOpenReceipt: onOpenReceipt),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.photo_camera_outlined, size: 15, color: AppColors.info),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'Lihat Bukti Pengiriman',
                  style: AppText.caption.w700.withColor(AppColors.info),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.info),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProofThumb extends StatelessWidget {
  const _ProofThumb({required this.info, required this.size, this.radius = 12, this.hero = false});

  final DeliveryProofInfo info;
  final double size;
  final double radius;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final photos = info.proof.allPhotos;
    Widget img = FoodImage(
      info.proof.photo,
      width: size,
      height: size,
      radius: radius,
      background: AppColors.cream50,
    );
    if (hero) img = Hero(tag: info.heroTag, child: img);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        img,
        if (photos.length > 1)
          Positioned(
            left: -4,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.orange600,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: AppColors.white, width: 1.5),
              ),
              child: Text('+${photos.length - 1}', style: AppText.micro.w800.white.copyWith(fontSize: 9)),
            ),
          ),
        Positioned(
          right: -3,
          bottom: -3,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.forest700,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.white, width: 2),
            ),
            child: Icon(Icons.zoom_in_rounded, size: size > 50 ? 13 : 10, color: AppColors.white),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Viewer layar penuh
// ---------------------------------------------------------------------------

class _DeliveryProofViewer extends StatefulWidget {
  const _DeliveryProofViewer({required this.info, required this.initialIndex, this.onOpenReceipt});

  final DeliveryProofInfo info;
  final int initialIndex;
  final VoidCallback? onOpenReceipt;

  @override
  State<_DeliveryProofViewer> createState() => _DeliveryProofViewerState();
}

class _DeliveryProofViewerState extends State<_DeliveryProofViewer> {
  late final List<String> _photos = widget.info.proof.allPhotos;
  late final List<String> _titles = [
    if (_photos.length <= 1)
      'Foto Penyerahan'
    else
      for (var i = 0; i < _photos.length; i++) 'Foto Penyerahan ${i + 1}',
    'Label Paket',
  ];
  late int _index = widget.initialIndex.clamp(0, _titles.length - 1);
  late final _pages = PageController(initialPage: _index);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int i) =>
      _pages.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Bilah atas
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.white),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bukti Pengiriman', style: AppText.cardTitle.white),
                        Text(
                          '${info.donation.id} · ${_titles[_index]}',
                          style: AppText.micro.copyWith(color: const Color(0xB3FFFFFF)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text('${_index + 1}/${_titles.length}', style: AppText.micro.w700.white.num),
                  ),
                ],
              ),
            ),
            // Foto (geser & cubit untuk perbesar)
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  for (var i = 0; i < _photos.length; i++)
                    _ZoomablePage(
                      child: _PhotoWithStamp(
                        info: info,
                        child: i == 0
                            ? Hero(
                                tag: info.heroTag,
                                child: FoodImage(_photos[i], fit: BoxFit.cover, background: AppColors.cream50),
                              )
                            : FoodImage(_photos[i], fit: BoxFit.cover, background: AppColors.cream50),
                      ),
                    ),
                  _ZoomablePage(
                    child: _PhotoWithStamp(info: info, child: _ParcelLabel(info: info)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Thumbnail horizontal agar rapi hingga banyak foto
            SizedBox(
              height: 60,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _titles.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: GestureDetector(
                          onTap: () => _goTo(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 58,
                            height: 58,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: i == _index ? AppColors.orange500 : const Color(0x33FFFFFF),
                                width: 2,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: i < _photos.length
                                  ? FoodImage(_photos[i], background: AppColors.cream50)
                                  : const ColoredBox(
                                      color: AppColors.white,
                                      child: Icon(Icons.qr_code_2_rounded, color: AppColors.forest700, size: 30),
                                    ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _ViewerInfoPanel(info: info, onOpenReceipt: widget.onOpenReceipt),
          ],
        ),
      ),
    );
  }
}

class _ZoomablePage extends StatelessWidget {
  const _ZoomablePage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 1,
      maxScale: 4,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: AspectRatio(aspectRatio: 3 / 4, child: child),
        ),
      ),
    );
  }
}

/// Foto + watermark kamera (waktu, wilayah, koordinat GPS, ID & kurir).
class _PhotoWithStamp extends StatelessWidget {
  const _PhotoWithStamp({required this.info, required this.child});

  final DeliveryProofInfo info;
  final Widget child;

  static const _shadow = [Shadow(color: Color(0xCC000000), blurRadius: 4, offset: Offset(0, 1))];

  @override
  Widget build(BuildContext context) {
    final stamp = AppText.caption.copyWith(color: AppColors.white, shadows: _shadow, height: 1.35);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          // Gradasi agar watermark tetap terbaca.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.5, 1],
                colors: [Color(0x00000000), Color(0x99000000)],
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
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
                  Text('Terverifikasi Shareasa', style: AppText.micro.w700.white),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.deliveredAt, style: stamp.copyWith(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 4),
                Text('JAWA TIMUR KOTA SURABAYA', style: stamp),
                Text(info.location.toUpperCase(), style: stamp, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (info.gps != null) Text(info.gps!, style: stamp.copyWith(fontFeatures: AppText.tabular)),
                const SizedBox(height: 4),
                Text(
                  '${info.donation.id}   [${info.proof.verifiedCode}] ${info.courier.toUpperCase()}',
                  style: stamp.copyWith(fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Label paket donasi (contoh foto ke-2 seperti resi pada paket kurir).
class _ParcelLabel extends StatelessWidget {
  const _ParcelLabel({required this.info});
  final DeliveryProofInfo info;

  @override
  Widget build(BuildContext context) {
    final d = info.donation;
    return ColoredBox(
      color: const Color(0xFF5A4A3E),
      child: Center(
        child: Transform.rotate(
          angle: -0.04,
          child: FractionallySizedBox(
            widthFactor: 0.84,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AppLogoBox(size: 24, radius: 6, padding: 1, shadow: false),
                      const SizedBox(width: 6),
                      Expanded(child: Text('SHAREASA', style: AppText.bodySm.w800.forest)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.textPrimary, width: 1.2),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(d.isFidyah ? 'FIDYAH' : 'DONASI', style: AppText.micro.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(height: 44, child: CustomPaint(painter: _BarcodePainter(d.id))),
                  const SizedBox(height: 4),
                  Text(d.id, textAlign: TextAlign.center, style: AppText.caption.w700.num.copyWith(letterSpacing: 2)),
                  const Divider(height: 18, color: AppColors.textPrimary),
                  _labelRow('Pengirim', d.umkmName),
                  _labelRow('Penerima', info.destination),
                  _labelRow('Isi', '${d.portions} porsi · ${d.foodName}'),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Transform.rotate(
                      angle: -0.18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.success, width: 2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('DITERIMA', style: AppText.caption.w800.success.copyWith(letterSpacing: 1.5)),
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

  Widget _labelRow(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 62, child: Text(k, style: AppText.micro.muted)),
            Expanded(
              child: Text(
                v,
                style: AppText.micro.w700.withColor(AppColors.textPrimary),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
}

class _BarcodePainter extends CustomPainter {
  _BarcodePainter(this.seed);
  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final bars = <double>[];
    for (final c in '*$seed*'.codeUnits) {
      for (var b = 0; b < 6; b++) {
        bars.add(((c >> b) & 1) == 1 ? 2.4 : 1.0);
      }
    }
    final total = bars.fold<double>(0, (a, b) => a + b) * 2;
    final unit = size.width / total;
    final paint = Paint()..color = AppColors.textPrimary;
    var x = 0.0;
    for (final w in bars) {
      canvas.drawRect(Rect.fromLTWH(x, 0, w * unit, size.height), paint);
      x += w * unit * 2;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.seed != seed;
}

class _ViewerInfoPanel extends StatelessWidget {
  const _ViewerInfoPanel({required this.info, this.onOpenReceipt});

  final DeliveryProofInfo info;
  final VoidCallback? onOpenReceipt;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(
                icon: Icons.inventory_2_outlined,
                bg: AppColors.successBg,
                fg: AppColors.success,
                size: 38,
                iconSize: 19,
                radius: 12,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Diterima oleh ${info.proof.receivedBy}', style: AppText.bodySm.w700, maxLines: 2),
                    Text(info.deliveredAt, style: AppText.micro.muted.num),
                  ],
                ),
              ),
              const StatusBadge('Selesai', tone: BadgeTone.success),
            ],
          ),
          if (info.proof.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(info.proof.note, style: AppText.caption, maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
          if (onOpenReceipt != null) ...[
            const SizedBox(height: 12),
            ShButton(
              label: 'Lihat E-Struk & Beri Ulasan',
              icon: Icons.receipt_long_outlined,
              variant: ShButtonVariant.secondary,
              small: true,
              block: true,
              onPressed: () {
                Navigator.of(context).pop();
                onOpenReceipt!();
              },
            ),
          ],
        ],
      ),
    );
  }
}
