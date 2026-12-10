import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/services/location_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../core/utils/maps.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../auth/state/auth_controller.dart';
import '../../../shared/widgets/online_badge.dart';

/// Titik lokasi acuan kampus Surabaya Timur agar jarak seperti ShopeeFood bisa langsung
/// diuji bahkan pada perangkat tanpa GPS (mis. desktop/web).
const surabayaLocationPresets = <({String label, double lat, double lng})>[
  (label: 'Kampus ITS Sukolilo', lat: -7.282356, lng: 112.794925),
  (label: 'UNAIR Kampus C (Mulyorejo)', lat: -7.267332, lng: 112.784805),
  (label: 'UNAIR Kampus B (Gubeng)', lat: -7.272197, lng: 112.758612),
];

/// Peta mini interaktif untuk menampilkan titik toko UMKM pada halaman detail.
class UmkmMiniMap extends StatelessWidget {
  const UmkmMiniMap({
    super.key,
    required this.umkm,
    this.userLocation,
    this.height = 185,
    this.onExpand,
  });

  final Umkm umkm;
  final ({double lat, double lng})? userLocation;
  final double height;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    if (!umkm.hasLocation) return const SizedBox.shrink();
    final storePoint = LatLng(umkm.lat!, umkm.lng!);
    final userPoint = userLocation == null ? null : LatLng(userLocation!.lat, userLocation!.lng);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: storePoint,
                initialZoom: 15.5,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.shareasa.app',
                ),
                MarkerLayer(
                  markers: [
                    if (userPoint != null)
                      Marker(
                        point: userPoint,
                        width: 24,
                        height: 24,
                        child: const _UserLocationDot(),
                      ),
                    Marker(
                      point: storePoint,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: const _PinMarker(icon: Icons.storefront_rounded, color: AppColors.orange600, selected: true),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              left: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${umkm.lat!.toStringAsFixed(5)}, ${umkm.lng!.toStringAsFixed(5)}',
                  style: AppText.micro.num.withColor(AppColors.textPrimary),
                ),
              ),
            ),
            if (onExpand != null)
              Positioned(
                right: 8,
                top: 8,
                child: Material(
                  color: const Color(0xF0FFFFFF),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  elevation: 1,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    onTap: onExpand,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.open_in_full_rounded, size: 14, color: AppColors.forest700),
                          const SizedBox(width: 4),
                          Text('Perbesar Peta', style: AppText.micro.w700.forest),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Peta interaktif penuh bergaya Google Maps / ShopeeFood:
/// menampilkan semua UMKM Surabaya dengan koordinat asli + opsional lembaga penyalur,
/// jarak dari lokasi pengguna, pratinjau menu, dan rute ke Google Maps.
class UmkmMapPage extends ConsumerStatefulWidget {
  const UmkmMapPage({super.key, this.focusUmkmId});

  final String? focusUmkmId;

  @override
  ConsumerState<UmkmMapPage> createState() => _UmkmMapPageState();
}

class _UmkmMapPageState extends ConsumerState<UmkmMapPage> {
  final _mapController = MapController();
  final _search = TextEditingController();

  String _query = '';
  bool _showRecipients = false;
  bool _locating = false;
  String? _selectedUmkmId;
  String? _selectedRecipientId;

  // Pusat default: Surabaya Timur (area ITS & UNAIR)
  static const _defaultCenter = LatLng(-7.2800, 112.7920);

  @override
  void initState() {
    super.initState();
    _selectedUmkmId = widget.focusUmkmId;
  }

  @override
  void dispose() {
    _search.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    try {
      final loc = await ref.read(locationServiceProvider).current();
      ref.read(appStoreProvider.notifier).setUserLocation(loc.lat, loc.lng);
      _mapController.move(LatLng(loc.lat, loc.lng), 14.2);
      if (mounted) showShToast(context, 'Lokasi GPS aktif. Jarak UMKM diperbarui.', ToastType.success);
    } on LocationFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _pickPreset() {
    showShSheet<void>(
      context,
      title: 'Pilih Titik Lokasi Acuan',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Gunakan GPS perangkat atau pilih titik sekitar kampus ITS / UNAIR untuk melihat jarak ke UMKM terdekat.',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          ShButton(
            label: 'Gunakan GPS Saat Ini',
            icon: Icons.my_location_rounded,
            block: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _useGps();
            },
          ),
          const SizedBox(height: 12),
          for (final p in surabayaLocationPresets) ...[
            OptionCard(
              selected: false,
              leading: const IconBox(icon: Icons.school_outlined, size: 34, iconSize: 18),
              title: p.label,
              subtitle: '${p.lat.toStringAsFixed(4)}, ${p.lng.toStringAsFixed(4)}',
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(appStoreProvider.notifier).setUserLocation(p.lat, p.lng);
                _mapController.move(LatLng(p.lat, p.lng), 14.2);
                showShToast(context, 'Titik lokasi disetel ke ${p.label}.', ToastType.success);
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  void _zoomBy(double delta) {
    final cam = _mapController.camera;
    _mapController.move(cam.center, (cam.zoom + delta).clamp(11.0, 18.5));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final role = ref.watch(authControllerProvider.select((a) => a.role));
    final userLoc = data.userLocation;

    final q = _query.trim().toLowerCase();
    final mappedUmkms = data.umkms.where((u) {
      if (!u.hasLocation) return false;
      if (q.isEmpty) return true;
      final foods = data.productsOfUmkm(u.id);
      return u.name.toLowerCase().contains(q) ||
          u.area.toLowerCase().contains(q) ||
          u.category.toLowerCase().contains(q) ||
          foods.any((f) => f.name.toLowerCase().contains(q));
    }).toList();

    // Urutkan terdekat bila lokasi pengguna aktif.
    if (userLoc != null) {
      mappedUmkms.sort((a, b) => (a.distanceKm ?? 999).compareTo(b.distanceKm ?? 999));
    }

    final selectedUmkm = _selectedUmkmId == null
        ? (mappedUmkms.isEmpty ? null : mappedUmkms.first)
        : mappedUmkms.where((u) => u.id == _selectedUmkmId).firstOrNull ??
            (mappedUmkms.isEmpty ? null : mappedUmkms.first);

    final selectedRecipient = _selectedRecipientId == null
        ? null
        : SurabayaDirectory.recipientById(_selectedRecipientId!);

    final initialCenter = () {
      if (widget.focusUmkmId != null) {
        final target = data.umkmById(widget.focusUmkmId);
        if (target != null && target.hasLocation) return LatLng(target.lat!, target.lng!);
      }
      if (userLoc != null) return LatLng(userLoc.lat, userLoc.lng);
      return _defaultCenter;
    }();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Peta UMKM Surabaya',
        actions: [
          ShButton(
            label: userLoc == null ? 'Set Lokasi' : 'Ganti Titik',
            icon: Icons.my_location_rounded,
            variant: ShButtonVariant.secondary,
            small: true,
            loading: _locating,
            onPressed: _pickPreset,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: widget.focusUmkmId != null ? 15.5 : 13.8,
              onTap: (_, _) => setState(() {
                _selectedRecipientId = null;
              }),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.shareasa.app',
              ),
              MarkerLayer(
                markers: [
                  if (_showRecipients)
                    for (final r in SurabayaDirectory.recipients)
                      Marker(
                        point: LatLng(r.lat, r.lng),
                        width: 34,
                        height: 34,
                        alignment: Alignment.topCenter,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedRecipientId = r.id;
                              _selectedUmkmId = null;
                            });
                            _mapController.move(LatLng(r.lat, r.lng), 15.0);
                          },
                          child: _PinMarker(
                            icon: Icons.volunteer_activism_rounded,
                            color: AppColors.forest700,
                            selected: selectedRecipient?.id == r.id,
                            compact: true,
                          ),
                        ),
                      ),
                  for (final u in mappedUmkms)
                    Marker(
                      point: LatLng(u.lat!, u.lng!),
                      width: 118,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedUmkmId = u.id;
                            _selectedRecipientId = null;
                          });
                          _mapController.move(LatLng(u.lat!, u.lng!), 15.2);
                        },
                        child: _UmkmPricePin(
                          umkm: u,
                          minPrice: _minPriceOf(data.productsOfUmkm(u.id)),
                          selected: selectedRecipient == null && selectedUmkm?.id == u.id,
                        ),
                      ),
                    ),
                  if (userLoc != null)
                    Marker(
                      point: LatLng(userLoc.lat, userLoc.lng),
                      width: 28,
                      height: 28,
                      child: const _UserLocationDot(),
                    ),
                ],
              ),
            ],
          ),

          // Bilah cari & filter overlay atas
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  elevation: 2,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  color: AppColors.white,
                  child: ShSearchBar(
                    controller: _search,
                    hint: 'Cari UMKM, area, atau menu (mis. KANE, mie ayam)...',
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _MapFilterPill(
                        icon: Icons.storefront_rounded,
                        label: '${mappedUmkms.length} UMKM',
                        active: true,
                        onTap: () {
                          if (mappedUmkms.isNotEmpty) {
                            final first = mappedUmkms.first;
                            setState(() {
                              _selectedUmkmId = first.id;
                              _selectedRecipientId = null;
                            });
                            _mapController.move(LatLng(first.lat!, first.lng!), 14.0);
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      _MapFilterPill(
                        icon: Icons.volunteer_activism_outlined,
                        label: _showRecipients ? 'Penyalur: Tampil' : 'Tampilkan Penyalur (57)',
                        active: _showRecipients,
                        onTap: () => setState(() => _showRecipients = !_showRecipients),
                      ),
                      const SizedBox(width: 8),
                      if (userLoc == null)
                        _MapFilterPill(
                          icon: Icons.near_me_outlined,
                          label: 'Aktifkan Jarak',
                          active: false,
                          onTap: _pickPreset,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Tombol kontrol zoom & GPS kanan
          Positioned(
            right: 12,
            top: 118,
            child: Column(
              children: [
                _MapControlBtn(icon: Icons.add_rounded, tooltip: 'Perbesar', onTap: () => _zoomBy(1)),
                const SizedBox(height: 6),
                _MapControlBtn(icon: Icons.remove_rounded, tooltip: 'Perkecil', onTap: () => _zoomBy(-1)),
                const SizedBox(height: 6),
                _MapControlBtn(
                  icon: Icons.my_location_rounded,
                  tooltip: 'Lokasi Saya',
                  onTap: _locating ? null : _useGps,
                ),
              ],
            ),
          ),

          // Kartu detail di bagian bawah (UMKM terpilih atau Penyalur terpilih)
          if (selectedRecipient != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: SafeArea(
                top: false,
                child: _RecipientMapCard(
                  recipient: selectedRecipient,
                  userLocation: userLoc,
                  umkms: mappedUmkms,
                  onSelectUmkm: (u) {
                    setState(() {
                      _selectedRecipientId = null;
                      _selectedUmkmId = u.id;
                    });
                    _mapController.move(LatLng(u.lat!, u.lng!), 15.2);
                  },
                ),
              ),
            )
          else if (selectedUmkm != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: SafeArea(
                top: false,
                child: _UmkmMapCard(
                  umkm: selectedUmkm,
                  foods: data.productsOfUmkm(selectedUmkm.id).where((p) => p.isAvailable).toList(),
                  role: role,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static int? _minPriceOf(List<FoodProduct> foods) {
    final active = foods.where((p) => p.isAvailable && p.pricePerPortion > 0).toList();
    if (active.isEmpty) return null;
    active.sort((a, b) => a.pricePerPortion.compareTo(b.pricePerPortion));
    return active.first.pricePerPortion;
  }
}

class _UmkmMapCard extends StatelessWidget {
  const _UmkmMapCard({required this.umkm, required this.foods, required this.role});

  final Umkm umkm;
  final List<FoodProduct> foods;
  final AppRole role;

  @override
  Widget build(BuildContext context) {
    final isBen = role == AppRole.beneficiary;
    final detailBase = isBen ? '/beneficiary' : '/donor';
    final dist = formatDistanceOrNull(umkm.distanceKm);

    return ShCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FoodImage(umkm.image, width: 52, height: 52, radius: AppRadius.md),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(umkm.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 6),
                        UmkmOnlineBadge(umkm: umkm, small: true),
                        if (dist != null) ...[
                          const SizedBox(width: 6),
                          StatusBadge(dist, tone: BadgeTone.forest),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (umkm.rating > 0) '★ ${umkm.rating}',
                        umkm.category,
                        if (umkm.owner.isNotEmpty) umkm.owner,
                      ].join(' · '),
                      style: AppText.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 12, color: AppColors.forest700),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            shortAreaOf(umkm).isNotEmpty ? '${shortAreaOf(umkm)} · ${umkm.address}' : umkm.address,
                            style: AppText.micro.muted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (foods.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Menu Tersedia (${foods.length})', style: AppText.micro.w700.secondary),
            const SizedBox(height: 6),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: foods.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = foods[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: () => context.push('$detailBase/food/${f.id}'),
                    child: Container(
                      width: 175,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.cream50,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(f.name, style: AppText.caption.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(
                            isBen ? '${f.stockAvailable} porsi tersedia' : '${formatRupiah(f.pricePerPortion)} / porsi',
                            style: AppText.micro.w700.forest.num,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ShButton(
                  label: 'Profil & Menu',
                  small: true,
                  block: true,
                  onPressed: () => context.push('$detailBase/umkm/${umkm.id}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GoogleMapsButton(
                  uri: GoogleMaps.route(destination: GoogleMaps.coords(umkm.lat!, umkm.lng!)),
                  label: 'Google Maps',
                  small: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecipientMapCard extends StatelessWidget {
  const _RecipientMapCard({
    required this.recipient,
    required this.userLocation,
    required this.umkms,
    required this.onSelectUmkm,
  });

  final RecipientInstitution recipient;
  final ({double lat, double lng})? userLocation;
  final List<Umkm> umkms;
  final ValueChanged<Umkm> onSelectUmkm;

  @override
  Widget build(BuildContext context) {
    final userDist = userLocation == null
        ? null
        : formatDistance(distanceKm(userLocation!.lat, userLocation!.lng, recipient.lat, recipient.lng));

    // Cari UMKM terdekat dari lembaga penyalur ini berdasarkan koordinat asli.
    (Umkm, double)? nearestUmkm;
    for (final u in umkms) {
      if (!u.hasLocation) continue;
      final d = distanceKm(recipient.lat, recipient.lng, u.lat!, u.lng!);
      if (nearestUmkm == null || d < nearestUmkm.$2) nearestUmkm = (u, d);
    }

    return ShCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBox(icon: Icons.volunteer_activism_rounded, bg: AppColors.sage100, fg: AppColors.forest700),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recipient.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      [recipient.kind.label, recipient.district, if (userDist != null) '$userDist dari kamu']
                          .join(' · '),
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(recipient.address, style: AppText.micro.muted, maxLines: 2, overflow: TextOverflow.ellipsis),
          if (nearestUmkm != null) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: () => onSelectUmkm(nearestUmkm!.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.sage50,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.sage400),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_rounded, size: 15, color: AppColors.forest700),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'UMKM terdekat: ${nearestUmkm.$1.name} (${formatDistance(nearestUmkm.$2)})',
                        style: AppText.caption.w600.forest,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.forest700),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ShButton(
                  label: 'Detail Lembaga',
                  small: true,
                  block: true,
                  onPressed: () => context.push('/directory/recipients/${recipient.id}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GoogleMapsButton(
                  uri: GoogleMaps.route(destination: GoogleMaps.coords(recipient.lat, recipient.lng)),
                  label: 'Google Maps',
                  small: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UmkmPricePin extends StatelessWidget {
  const _UmkmPricePin({required this.umkm, this.minPrice, required this.selected});

  final Umkm umkm;
  final int? minPrice;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppColors.orange600 : AppColors.forest700;
    final priceLabel = minPrice == null
        ? umkm.name
        : 'Rp ${(minPrice! / 1000).toStringAsFixed(minPrice! % 1000 == 0 ? 0 : 1)}rb';
    final dist = formatDistanceOrNull(umkm.distanceKm);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.white, width: selected ? 2 : 1.5),
            boxShadow: AppShadows.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storefront_rounded, size: 12, color: AppColors.white),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  dist != null ? '$priceLabel · $dist' : priceLabel,
                  style: AppText.micro.w700.white.copyWith(fontSize: 10.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.white, width: 1.5),
          ),
        ),
      ],
    );
  }
}

class _PinMarker extends StatelessWidget {
  const _PinMarker({required this.icon, required this.color, required this.selected, this.compact = false});

  final IconData icon;
  final Color color;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? (selected ? 32.0 : 26.0) : (selected ? 40.0 : 34.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: 2.5),
        boxShadow: AppShadows.sm,
      ),
      child: Icon(icon, size: size * 0.52, color: AppColors.white),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0x331A73E8),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: const Color(0xFF1A73E8),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.white, width: 2.5),
        ),
      ),
    );
  }
}

class _MapFilterPill extends StatelessWidget {
  const _MapFilterPill({required this.icon, required this.label, required this.active, required this.onTap});

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.forest700 : AppColors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: active ? AppColors.white : AppColors.forest700),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppText.micro.w700.copyWith(color: active ? AppColors.white : AppColors.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapControlBtn extends StatelessWidget {
  const _MapControlBtn({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      elevation: 2,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: AppColors.forest700),
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
