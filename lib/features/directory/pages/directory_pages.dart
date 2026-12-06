import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/maps.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/vendor_coordinates.dart';
import '../../../core/utils/geo.dart' show formatDistance;
import '../../../core/utils/geo.dart' as geo;
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../auth/state/auth_controller.dart';

// ----------------------------------------------------------------------------- utilitas

IconData vendorCategoryIcon(VendorCategory c) => switch (c) {
      VendorCategory.katering => Icons.lunch_dining_outlined,
      VendorCategory.sembako => Icons.shopping_basket_outlined,
      VendorCategory.kurma => Icons.spa_outlined,
      VendorCategory.atk => Icons.edit_note_rounded,
      VendorCategory.konveksi => Icons.checkroom_outlined,
    };

IconData recipientKindIcon(RecipientKind k) => switch (k) {
      RecipientKind.pantiAsuhan => Icons.child_care_outlined,
      RecipientKind.pantiWerdha => Icons.elderly_outlined,
      RecipientKind.rusunawa => Icons.apartment_outlined,
    };

String formatKm(double km) => '${km.toStringAsFixed(1).replaceAll('.', ',')} km';

String _kindChip(RecipientKind k) => switch (k) {
      RecipientKind.pantiAsuhan => 'Panti Asuhan',
      RecipientKind.pantiWerdha => 'Panti Werdha',
      RecipientKind.rusunawa => 'Rusunawa',
    };

bool _matches(String text, String query) => text.toLowerCase().contains(query.trim().toLowerCase());

List<RecipientInstitution> filterRecipients({String query = '', String kind = 'Semua', String region = 'Semua'}) => [
      for (final r in SurabayaDirectory.recipients)
        if ((kind.startsWith('Semua') || _kindChip(r.kind) == kind) &&
            (region.startsWith('Semua') || r.region == region) &&
            (query.trim().isEmpty || _matches('${r.name} ${r.district} ${r.address}', query)))
          r,
    ];

void _copy(BuildContext context, String text, String label) {
  Clipboard.setData(ClipboardData(text: text));
  showShToast(context, '$label disalin.', ToastType.success);
}

class _SourceNote extends StatelessWidget {
  const _SourceNote();

  @override
  Widget build(BuildContext context) => ShCard(
        soft: true,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.info),
            const SizedBox(width: 8),
            Expanded(child: Text(SurabayaDirectory.sourceNote, style: AppText.caption)),
          ],
        ),
      );
}

// ----------------------------------------------------------------------------- DIR-01 direktori

/// Direktori Surabaya: lembaga penerima (57) & vendor UMKM (47).
class DirectoryPage extends StatefulWidget {
  const DirectoryPage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends State<DirectoryPage> {
  late int _tab = widget.initialTab;
  final _search = TextEditingController();
  String _query = '';
  String _kind = 'Semua Jenis';
  String _region = 'Semua Wilayah';
  String _category = 'Semua';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _switchTab(int i) => setState(() {
        _tab = i;
        _search.clear();
        _query = '';
      });

  @override
  Widget build(BuildContext context) {
    final recipients = filterRecipients(query: _query, kind: _kind, region: _region);
    final vendors = [
      for (final v in SurabayaDirectory.vendors)
        if ((_category == 'Semua' || v.category.shortLabel == _category) &&
            (_query.trim().isEmpty || _matches(v.name, _query)))
          v,
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Direktori Surabaya'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSegmented(
            options: [
              'Lembaga Penerima (${SurabayaDirectory.recipients.length})',
              'Vendor UMKM (${SurabayaDirectory.vendors.length})',
            ],
            index: _tab,
            onChanged: _switchTab,
          ),
          const SizedBox(height: 12),
          ShSearchBar(
            controller: _search,
            hint: _tab == 0 ? 'Cari panti, rusun, atau kecamatan...' : 'Cari nama vendor...',
            onChanged: (v) => setState(() => _query = v),
            onClear: () => setState(() {
              _search.clear();
              _query = '';
            }),
          ),
          const SizedBox(height: 12),
          if (_tab == 0) ...[
            ChipRow(
              options: const ['Semua Jenis', 'Panti Asuhan', 'Panti Werdha', 'Rusunawa'],
              selected: _kind,
              onSelected: (v) => setState(() => _kind = v),
            ),
            const SizedBox(height: 8),
            ChipRow(
              options: const ['Semua Wilayah', ...SurabayaDirectory.regions],
              selected: _region,
              onSelected: (v) => setState(() => _region = v),
            ),
            const SizedBox(height: 12),
            Text('${recipients.length} lembaga ditemukan', style: AppText.caption),
            const SizedBox(height: 8),
            if (recipients.isEmpty)
              const StateBox(
                icon: Icons.search_off_rounded,
                title: 'Tidak Ditemukan',
                message: 'Coba kata kunci atau filter lain.',
              )
            else
              for (final r in recipients) ...[
                RecipientTile(recipient: r, onTap: () => context.push('/directory/recipients/${r.id}')),
                const SizedBox(height: 10),
              ],
          ] else ...[
            ChipRow(
              options: ['Semua', for (final c in VendorCategory.values) c.shortLabel],
              selected: _category,
              onSelected: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: 12),
            Text('${vendors.length} vendor ditemukan', style: AppText.caption),
            const SizedBox(height: 8),
            if (vendors.isEmpty)
              const StateBox(
                icon: Icons.search_off_rounded,
                title: 'Tidak Ditemukan',
                message: 'Coba kata kunci atau kategori lain.',
              )
            else
              for (final v in vendors) ...[
                _VendorTile(vendor: v),
                const SizedBox(height: 10),
              ],
          ],
          const SizedBox(height: 8),
          const _SourceNote(),
        ],
      ),
    );
  }
}

class RecipientTile extends ConsumerWidget {
  const RecipientTile({super.key, required this.recipient, required this.onTap, this.selected = false});

  final RecipientInstitution recipient;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = recipient;
    final me = ref.watch(appStoreProvider.select((d) => d.userLocation));
    final katering = SurabayaDirectory.nearestOf(r, VendorCategory.katering);
    return ShCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: selected ? AppColors.forest700 : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(icon: recipientKindIcon(r.kind), size: 40, iconSize: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.name, style: AppText.bodySm.w700, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('Kec. ${r.district} · ${r.regionLabel}', style: AppText.caption),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(_kindChip(r.kind), tone: BadgeTone.forest),
                    if (me != null)
                      StatusBadge(
                        '${formatDistance(geo.distanceKm(me.lat, me.lng, r.lat, r.lng))} dari kamu',
                        tone: BadgeTone.info,
                        icon: Icons.my_location_rounded,
                      ),
                    if (katering != null)
                      StatusBadge('Katering ${formatKm(katering.$2)}', tone: BadgeTone.orange, icon: Icons.near_me_outlined),
                  ],
                ),
              ],
            ),
          ),
          Icon(
            selected ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
            color: selected ? AppColors.forest700 : AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}

class _VendorTile extends ConsumerWidget {
  const _VendorTile({required this.vendor});

  final DirectoryVendor vendor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final served = SurabayaDirectory.servedBy(vendor.id).length;
    final me = ref.watch(appStoreProvider.select((d) => d.userLocation));
    final at = vendor.location;
    final distance = me == null || at == null ? null : geo.distanceKm(me.lat, me.lng, at.lat, at.lng);
    return ShCard(
      onTap: () => context.push('/directory/vendors/${vendor.id}'),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBox(icon: vendorCategoryIcon(vendor.category), size: 40, iconSize: 20, bg: AppColors.orange100, fg: AppColors.orange600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vendor.name, style: AppText.bodySm.w700, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  served == 0
                      ? vendor.category.label
                      : '${vendor.category.label} · terdekat untuk $served lembaga',
                  style: AppText.caption,
                ),
                if (distance != null) ...[
                  const SizedBox(height: 6),
                  StatusBadge('${formatDistance(distance)} dari kamu', tone: BadgeTone.info, icon: Icons.my_location_rounded),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

/// Baris "Lembaga Tujuan" untuk detail transaksi; `null` bila tidak ada tujuan.
KvRow? targetRecipientKv(BuildContext context, String recipientId) {
  final r = SurabayaDirectory.recipientById(recipientId);
  if (r == null) return null;
  return KvRow(
    label: 'Lembaga Tujuan',
    valueWidget: InkWell(
      onTap: () => context.push('/directory/recipients/${r.id}'),
      child: Text(r.name, style: AppText.bodySm.w700.forest, textAlign: TextAlign.right),
    ),
  );
}

/// Kartu pintasan ke direktori (dipakai di beranda donatur).
class DirectoryEntryCard extends StatelessWidget {
  const DirectoryEntryCard({super.key});

  @override
  Widget build(BuildContext context) => ShCard(
        onTap: () => context.push('/directory'),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const IconBox(icon: Icons.volunteer_activism_outlined, size: 44, iconSize: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Lembaga Penerima Surabaya', style: AppText.bodySm.w700),
                  const SizedBox(height: 2),
                  Text(
                    '${SurabayaDirectory.recipients.length} panti & rusunawa · '
                    '${SurabayaDirectory.vendors.length} vendor terdekat',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      );
}

// ----------------------------------------------------------------------------- DIR-02 detail lembaga

class RecipientDetailPage extends ConsumerWidget {
  const RecipientDetailPage({super.key, required this.recipientId});

  final String recipientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = SurabayaDirectory.recipientById(recipientId);
    if (r == null) {
      return Scaffold(
        backgroundColor: AppColors.bgApp,
        appBar: const ShTopBar(title: 'Lembaga Penerima'),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: StateBox(
            icon: Icons.search_off_rounded,
            title: 'Lembaga Tidak Ditemukan',
            message: 'Data lembaga ini tidak ada di direktori.',
          ),
        ),
      );
    }
    final isDonor = ref.watch(authControllerProvider).role == AppRole.donor;
    final store = ref.read(appStoreProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Lembaga Penerima'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBox(icon: recipientKindIcon(r.kind), size: 48, iconSize: 24),
                    const SizedBox(width: 12),
                    Expanded(child: Text(r.name, style: AppText.title)),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(r.kind.label, tone: BadgeTone.forest),
                    StatusBadge(r.regionLabel, tone: BadgeTone.info),
                    const StatusBadge('Belum terverifikasi', tone: BadgeTone.neutral),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ShCard(
            child: Column(
              children: [
                KvRow(label: 'Kecamatan', value: r.district),
                KvRow(label: 'Alamat', value: r.address),
                KvRow(
                  label: 'Telepon',
                  valueWidget: r.phone.isEmpty
                      ? Text('Tidak tersedia', style: AppText.bodySm.muted)
                      : InkWell(
                          onTap: () => _copy(context, r.phone, 'Nomor telepon'),
                          child: Text(r.phone, style: AppText.bodySm.w700.forest),
                        ),
                ),
                KvRow(
                  label: 'Koordinat',
                  last: true,
                  valueWidget: InkWell(
                    onTap: () => _copy(context, r.coords, 'Koordinat'),
                    child: Text(r.coords, style: AppText.bodySm.w700.forest),
                  ),
                ),
                const SizedBox(height: 12),
                // Rute dari lokasi pengguna saat ini (GPS) ke koordinat lembaga.
                GoogleMapsButton(
                  uri: GoogleMaps.route(destination: GoogleMaps.coords(r.lat, r.lng)),
                  label: 'Rute ke Sini (Google Maps)',
                  small: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Bantuan yang Cocok'),
          ShCard(soft: true, child: Text(r.kind.suitableAid, style: AppText.bodySm)),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Vendor Terdekat'),
          MenuList(
            children: [
              for (final c in VendorCategory.values)
                if (SurabayaDirectory.nearestOf(r, c) case final n?)
                  MenuRow(
                    icon: vendorCategoryIcon(c),
                    title: n.$1.name,
                    subtitle: c.label,
                    trailing: Text(formatKm(n.$2), style: AppText.bodySm.w700.forest),
                    onTap: () => context.push('/directory/vendors/${n.$1.id}'),
                  ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Jarak = perkiraan jarak jalan dari dokumen tim.', style: AppText.micro.muted),
          const SizedBox(height: 16),
          const _SourceNote(),
          if (isDonor) ...[
            const SizedBox(height: 20),
            ShButton(
              label: 'Donasi Makanan ke Lembaga Ini',
              icon: Icons.card_giftcard_rounded,
              block: true,
              onPressed: () {
                store.updateDonationDraft((d) => d.copyWith(targetRecipientId: r.id));
                context.push('/donor/donate/new');
              },
            ),
            const SizedBox(height: 10),
            ShButton(
              label: 'Salurkan Fidyah ke Lembaga Ini',
              icon: Icons.calculate_outlined,
              variant: ShButtonVariant.outline,
              block: true,
              onPressed: () {
                store.updateFidyahDraft((d) => d.copyWith(targetRecipientId: r.id));
                context.go('/donor/fidyah/calculator');
              },
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------- DIR-03 detail vendor

class VendorDetailPage extends StatelessWidget {
  const VendorDetailPage({super.key, required this.vendorId});

  final String vendorId;

  @override
  Widget build(BuildContext context) {
    final v = SurabayaDirectory.vendorById(vendorId);
    if (v == null) {
      return Scaffold(
        backgroundColor: AppColors.bgApp,
        appBar: const ShTopBar(title: 'Vendor UMKM'),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: StateBox(
            icon: Icons.search_off_rounded,
            title: 'Vendor Tidak Ditemukan',
            message: 'Data vendor ini tidak ada di direktori.',
          ),
        ),
      );
    }
    final served = SurabayaDirectory.servedBy(v.id);
    final examples = SurabayaDirectory.examplesFor(v.category);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Vendor UMKM'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBox(
                      icon: vendorCategoryIcon(v.category),
                      size: 48,
                      iconSize: 24,
                      bg: AppColors.orange100,
                      fg: AppColors.orange600,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(v.name, style: AppText.title)),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(v.category.label, tone: BadgeTone.orange),
                    const StatusBadge('Calon mitra · belum bergabung', tone: BadgeTone.neutral),
                  ],
                ),
                const SizedBox(height: 12),
                GoogleMapsButton(uri: GoogleMaps.place('${v.name}, Surabaya'), label: 'Cari di Google Maps', small: true),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Contoh Produk'),
          for (final p in examples) ...[
            ShCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(p.name, style: AppText.bodySm.w700)),
                      StatusBadge(p.feature, tone: p.feature == 'Fidyah' ? BadgeTone.orange : BadgeTone.forest),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(p.contents, style: AppText.caption),
                  const SizedBox(height: 8),
                  Text(
                    p.price == null ? 'Harga: cek ke vendor' : '${formatRupiah(p.price!)} per hari per orang',
                    style: AppText.bodySm.w700.forest,
                  ),
                  if (p.basis.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(p.basis, style: AppText.micro.muted),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          SectionHeader(title: 'Vendor Terdekat untuk (${served.length})'),
          if (served.isEmpty)
            const StateBox(
              icon: Icons.near_me_disabled_outlined,
              title: 'Belum Jadi yang Terdekat',
              message: 'Di data ini, vendor ini bukan pilihan terdekat untuk lembaga mana pun.',
            )
          else
            MenuList(
              children: [
                for (final (r, km) in served)
                  MenuRow(
                    icon: recipientKindIcon(r.kind),
                    title: r.name,
                    subtitle: 'Kec. ${r.district}',
                    trailing: Text(formatKm(km), style: AppText.bodySm.w700.forest),
                    onTap: () => context.push('/directory/recipients/${r.id}'),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          const _SourceNote(),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------- pemilih lembaga tujuan

/// Membuka lembar pencarian lembaga. Mengembalikan id lembaga, `''` bila dikosongkan,
/// atau `null` bila ditutup tanpa memilih.
Future<String?> showRecipientPicker(BuildContext context, {String selectedId = ''}) => showShSheet<String>(
      context,
      title: 'Pilih Lembaga Tujuan',
      builder: (ctx) => _RecipientPicker(selectedId: selectedId),
    );

class _RecipientPicker extends StatefulWidget {
  const _RecipientPicker({required this.selectedId});

  final String selectedId;

  @override
  State<_RecipientPicker> createState() => _RecipientPickerState();
}

class _RecipientPickerState extends State<_RecipientPicker> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = filterRecipients(query: _query);
    // showShSheet sudah membungkus isi dengan SingleChildScrollView.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShSearchBar(
          controller: _search,
          hint: 'Cari panti, rusun, atau kecamatan...',
          onChanged: (v) => setState(() => _query = v),
          onClear: () => setState(() {
            _search.clear();
            _query = '';
          }),
        ),
        if (widget.selectedId.isNotEmpty) ...[
          const SizedBox(height: 8),
          ShButton(
            label: 'Tanpa Lembaga Tujuan',
            variant: ShButtonVariant.ghost,
            block: true,
            onPressed: () => Navigator.of(context).pop(''),
          ),
        ],
        const SizedBox(height: 12),
        if (list.isEmpty)
          const StateBox(
            icon: Icons.search_off_rounded,
            title: 'Tidak Ditemukan',
            message: 'Coba kata kunci lain.',
          ),
        for (final r in list) ...[
          RecipientTile(
            recipient: r,
            selected: r.id == widget.selectedId,
            onTap: () => Navigator.of(context).pop(r.id),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Kolom form "Lembaga Tujuan (Opsional)" untuk donasi & fidyah.
class RecipientTargetField extends StatelessWidget {
  const RecipientTargetField({super.key, required this.selectedId, required this.onChanged});

  final String selectedId;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final id = await showRecipientPicker(context, selectedId: selectedId);
    if (id != null) onChanged(id);
  }

  @override
  Widget build(BuildContext context) {
    final r = SurabayaDirectory.recipientById(selectedId);
    final katering = r == null ? null : SurabayaDirectory.nearestOf(r, VendorCategory.katering);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ShFieldLabel('Lembaga Penerima Tujuan (Opsional)'),
        const SizedBox(height: 8),
        if (r == null)
          OptionCard(
            selected: false,
            leading: const IconBox(icon: Icons.volunteer_activism_outlined, size: 32, iconSize: 16),
            title: 'Pilih panti / rusunawa di Surabaya',
            subtitle: '57 lembaga dari direktori',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            onTap: () => _pick(context),
          )
        else
          OptionCard(
            selected: true,
            leading: IconBox(icon: recipientKindIcon(r.kind), size: 32, iconSize: 16),
            title: r.name,
            subtitle: katering == null
                ? 'Kec. ${r.district}'
                : 'Kec. ${r.district} · katering terdekat: ${katering.$1.name} (${formatKm(katering.$2)})',
            trailing: Text('Ubah', style: AppText.label.forest),
            onTap: () => _pick(context),
          ),
      ],
    );
  }
}
