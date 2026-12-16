import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/notification_sound.dart';
import '../../../core/services/system_notifications.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/nav_buttons.dart';
import '../../auth/state/auth_controller.dart';

/// GEN-09 — Konfirmasi keluar.
Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  final isDemo = ref.read(authControllerProvider).isDemo;
  final ok = await showShConfirm(
    context,
    title: 'Keluar dari Shareasa?',
    message: isDemo
        ? 'Sesi demo Anda akan diakhiri. Perubahan data contoh tetap tersimpan selama aplikasi terbuka.'
        : 'Anda akan keluar dari akun ini. Masuk kembali kapan saja dengan email Anda.',
    confirmLabel: 'Ya, Keluar',
    danger: true,
  );
  if (!ok || !context.mounted) return;
  await ref.read(authControllerProvider.notifier).logout();
  if (!context.mounted) return;
  showShToast(context, 'Anda telah keluar dari akun.');
  context.go('/login');
}

/// DON-17 / UMKM-12 / PEN-13 — Profil (satu layar, menyesuaikan peran).
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key, required this.role});
  final AppRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final auth = ref.watch(authControllerProvider);
    final isRemote = ref.watch(syncEnabledProvider);
    final prof = data.profileOf(role);
    final isUmkm = role == AppRole.umkm;
    final base = '/${role.path}';

    final (String l1, String v1, String l2, String v2) = switch (role) {
      AppRole.donor => (
        'Total Berbagi',
        formatRupiah(data.donations.fold<int>(0, (s, d) => s + d.totalAmount)),
        'Porsi Tersalurkan',
        '${data.donations.fold<int>(0, (s, d) => s + d.portions)} Porsi',
      ),
      AppRole.umkm => (
        'Menu Terdaftar',
        '${data.productsOfUmkm(data.myUmkmId).length} Produk',
        'Total Porsi Disalurkan',
        '${(data.umkmById(data.myUmkmId)?.totalDistributed ?? 0) + data.requests.where((r) => r.umkmId == data.myUmkmId && r.status == RequestStatus.received).length} Porsi',
      ),
      AppRole.beneficiary => (
        'Makanan Diterima',
        '${data.requests.where((r) => (isRemote || r.beneficiaryName == prof.name) && r.status == RequestStatus.received).length} Paket',
        'Anggota Keluarga',
        '${prof.householdSize} Orang',
      ),
      AppRole.admin => (
        'Mitra UMKM',
        '${data.umkms.length} Mitra',
        'Total Pesanan',
        '${data.donations.length} Transaksi',
      ),
    };

    final badge = switch (role) {
      AppRole.umkm => prof.verified ? 'Mitra UMKM Terverifikasi' : 'Mitra UMKM · Belum Terverifikasi',
      AppRole.beneficiary => prof.verified ? 'Penerima Terverifikasi' : 'Penerima Manfaat',
      AppRole.donor => prof.tier,
      AppRole.admin => 'Administrator Sistem',
    };

    Future<void> switchRole() => showShSheet<void>(
      context,
      title: 'Ganti Peran Demo',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Pilih peran untuk menguji dasbor dan alur fitur masing-masing pengguna.', style: AppText.caption),
          const SizedBox(height: 12),
          for (final r in AppRole.publicRoles) ...[
            ShButton(
              label: switch (r) {
                AppRole.donor => 'Donatur (Nadia Kusuma)',
                AppRole.umkm => 'Mitra UMKM (Warung Ibu Sari)',
                AppRole.beneficiary => 'Penerima (Bapak Hendra)',
                AppRole.admin => 'Administrator',
              },
              variant: r == role ? ShButtonVariant.primary : ShButtonVariant.secondary,
              block: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                ref.read(authControllerProvider.notifier).switchDemoRole(r);
                showShToast(context, 'Peran berhasil diganti.', ToastType.success);
                context.go(r.homeRoute);
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.bgApp,
        body: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            HeroForest(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 28),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(isUmkm ? 'Profil UMKM' : 'Profil Saya', style: AppText.title.white)),
                      const NotificationBellButton(glass: true),
                      const SizedBox(width: 8),
                      ShIconButton(
                        icon: Icons.settings_outlined,
                        style: ShIconButtonStyle.glass,
                        iconSize: 19,
                        tooltip: 'Pengaturan',
                        onTap: () => context.push('$base/settings'),
                      ),
                      const SizedBox(width: 8),
                      ShIconButton(
                        icon: Icons.logout_rounded,
                        style: ShIconButtonStyle.glass,
                        iconSize: 19,
                        tooltip: 'Keluar dari Akun',
                        onTap: () => confirmLogout(context, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // Ketuk untuk ganti foto profil (Supabase Storage → bucket `profile-pictures`).
                      ProfileAvatar(
                        initials: initialsOf(isUmkm && prof.storeName.isNotEmpty ? prof.storeName : prof.name),
                        imageUrl: prof.avatarUrl,
                        editable: true,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isUmkm && prof.storeName.isNotEmpty ? prof.storeName : prof.name,
                              style: AppText.section.white,
                            ),
                            Text(prof.email, style: AppText.caption.copyWith(color: const Color(0xD1FFFFFF))),
                            const SizedBox(height: 8),
                            StatusBadge(badge, tone: BadgeTone.white),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: KpiCard(label: l1, value: v1),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: KpiCard(label: l2, value: v2, valueColor: AppColors.orange600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ShCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isUmkm ? 'Lokasi & Jam Buka' : 'Lokasi', style: AppText.caption),
                        const SizedBox(height: 4),
                        Text(prof.address.isEmpty ? '-' : prof.address, style: AppText.bodySm.w600),
                        if (isUmkm && prof.openHours.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(prof.openHours, style: AppText.caption),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  MenuList(
                    children: [
                      if (isUmkm) ...[
                        MenuRow(
                          icon: Icons.analytics_outlined,
                          title: 'Dasbor Analitik UMKM',
                          subtitle: 'Omzet, tren pembelian, dan produk terlaris toko',
                          onTap: () => context.push('/umkm/analytics'),
                        ),
                        MenuRow(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Dompet & Pencairan Dana',
                          subtitle: 'Saldo rekening Shareasa & konfirmasi pencairan',
                          onTap: () => context.push('/umkm/wallet'),
                        ),
                      ],
                      MenuRow(
                        icon: Icons.edit_outlined,
                        title: isUmkm ? 'Edit Informasi UMKM' : 'Edit Profil',
                        subtitle: 'Perbarui nama, alamat, dan kontak',
                        onTap: () => context.push('$base/profile/edit'),
                      ),
                      MenuRow(
                        icon: Icons.settings_outlined,
                        title: 'Pengaturan Aplikasi',
                        subtitle: 'Notifikasi, preferensi tampilan',
                        onTap: () => context.push('$base/settings'),
                      ),
                      MenuRow(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Chat Transaksi',
                        subtitle: 'Percakapan Donatur, UMKM, & Penerima per transaksi',
                        onTap: () => context.push('/chat'),
                      ),
                      if (auth.isDemo)
                        MenuRow(
                          icon: Icons.swap_horiz_rounded,
                          title: 'Ganti Peran Demo',
                          subtitle: 'Coba tampilan Donatur, UMKM, atau Penerima',
                          onTap: switchRole,
                        ),
                      MenuRow(
                        icon: Icons.volunteer_activism_outlined,
                        title: 'Direktori Surabaya',
                        subtitle: 'Lembaga penerima & vendor UMKM terdekat',
                        onTap: () => context.push('/directory'),
                      ),
                      MenuRow(
                        icon: Icons.star_outline_rounded,
                        title: 'Rating & Laporan Saya',
                        subtitle: 'Ulasan yang Anda terima & status laporan',
                        onTap: () => context.push('/feedback'),
                      ),
                      MenuRow(
                        icon: Icons.help_outline_rounded,
                        title: 'Bantuan & FAQ',
                        subtitle: 'FAQ ${roleNoun(role)}',
                        onTap: () => context.push('/help?role=${role.path}'),
                      ),
                      MenuRow(
                        icon: Icons.assignment_return_outlined,
                        title: 'Kebijakan & Pengajuan Retur',
                        subtitle: 'Garansi penggantian & komplain penyaluran',
                        onTap: () => context.push('/return-policy'),
                      ),
                      MenuRow(
                        icon: Icons.info_outline_rounded,
                        title: 'Tentang Shareasa',
                        onTap: () => context.push('/about'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ShButton(
                    label: 'Keluar dari Akun',
                    icon: Icons.logout_rounded,
                    variant: ShButtonVariant.danger,
                    block: true,
                    onPressed: () => confirmLogout(context, ref),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// DON-18 / UMKM-13 / PEN-14 — Edit Profil.
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key, required this.role});
  final AppRole role;

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final UserProfile _p = ref.read(appStoreProvider).profileOf(widget.role);
  late final _store = TextEditingController(text: _p.storeName);
  late final _name = TextEditingController(text: _p.name);
  late final _email = TextEditingController(text: _p.email);
  late final _city = TextEditingController(text: _p.city);
  late final _address = TextEditingController(text: _p.address);
  late final _hours = TextEditingController(text: _p.openHours);
  late final _household = TextEditingController(text: '${_p.householdSize}');
  late final _bio = TextEditingController(text: _p.bio);
  late String _category = CatalogOptions.umkmCategories.contains(_p.category)
      ? _p.category
      : CatalogOptions.umkmCategories.first;
  bool _saving = false;

  /// UMKM: lokasi toko (GPS saat penjual berada di toko) → `umkm.lat/lng` di Supabase.
  late double? _storeLat = _p.storeLat;
  late double? _storeLng = _p.storeLng;
  bool _locating = false;

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final loc = await ref.read(locationServiceProvider).current();
      if (!mounted) return;
      setState(() {
        _storeLat = loc.lat;
        _storeLng = loc.lng;
      });
      showShToast(context, 'Lokasi toko diambil. Tekan Simpan untuk menyimpan.', ToastType.success);
    } on LocationFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  bool get _isUmkm => widget.role == AppRole.umkm;
  bool get _isBen => widget.role == AppRole.beneficiary;

  @override
  void dispose() {
    for (final c in [_store, _name, _email, _city, _address, _hours, _household, _bio]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    UserProfile updated = _p;
    ref.read(appStoreProvider.notifier).updateProfile(widget.role, (p) {
      updated = p.copyWith(
        name: _name.text.trim(),
        email: _email.text.trim(),
        city: _city.text.trim(),
        address: _address.text.trim(),
        bio: _bio.text.trim(),
        storeName: _isUmkm ? _store.text.trim() : null,
        openHours: _isUmkm ? _hours.text.trim() : null,
        category: _isUmkm ? _category : null,
        householdSize: _isBen ? (int.tryParse(_household.text) ?? 1) : null,
        storeLat: _isUmkm ? _storeLat : null,
        storeLng: _isUmkm ? _storeLng : null,
      );
      return updated;
    });
    await ref.read(authControllerProvider.notifier).syncProfile(updated);
    if (!mounted) return;
    showShToast(context, 'Perubahan profil berhasil disimpan!', ToastType.success);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final isDemo = ref.watch(authControllerProvider.select((a) => a.isDemo));
    final currentProf = ref.watch(appStoreProvider.select((s) => s.profileOf(widget.role)));
    final avatarLabel = _isUmkm && currentProf.storeName.isNotEmpty ? currentProf.storeName : currentProf.name;
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: _isUmkm ? 'Edit Informasi UMKM' : 'Edit Profil'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            ShCard(
              soft: true,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  ProfileAvatar(
                    initials: initialsOf(avatarLabel),
                    imageUrl: currentProf.avatarUrl,
                    size: 62,
                    editable: true,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Foto Profil', style: AppText.bodySm.w700),
                        const SizedBox(height: 2),
                        Text(
                          currentProf.avatarUrl != null && currentProf.avatarUrl!.isNotEmpty
                              ? 'Ketuk foto untuk mengganti dari galeri/kamera atau menghapus foto.'
                              : 'Belum memasang foto. Ketuk ikon kamera untuk unggah dari galeri.',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_isUmkm) ...[
              ShTextField(
                label: 'Nama Usaha UMKM',
                controller: _store,
                required: true,
                validator: Validators.required(),
              ),
              gap,
            ],
            ShTextField(
              label: _isUmkm ? 'Nama Pemilik' : 'Nama Lengkap',
              controller: _name,
              required: true,
              validator: Validators.all([Validators.required(), Validators.minLength(3)]),
            ),
            gap,
            ShTextField(
              label: 'Email',
              controller: _email,
              required: true,
              readOnly: !isDemo,
              helper: isDemo ? null : 'Email akun tidak dapat diubah dari aplikasi.',
              keyboardType: TextInputType.emailAddress,
              validator: Validators.all([Validators.required(), Validators.email()]),
            ),
            gap,
            ShTextField(label: 'Kota / Area', controller: _city, required: true, validator: Validators.required()),
            gap,
            ShTextField(
              label: 'Alamat Lengkap',
              controller: _address,
              required: true,
              maxLines: 3,
              minLines: 3,
              validator: Validators.required(),
            ),
            if (_isUmkm) ...[
              gap,
              ShTextField(
                label: 'Jam Operasional',
                controller: _hours,
                required: true,
                validator: Validators.required(),
              ),
              gap,
              ShDropdown<String>(
                label: 'Kategori Kuliner',
                value: _category,
                items: CatalogOptions.umkmCategories,
                onChanged: (v) => setState(() => _category = v),
              ),
              gap,
              // Koordinat toko: dipakai menghitung jarak toko ke pembeli/penerima.
              ShCard(
                soft: true,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Lokasi Toko', style: AppText.bodySm.w700),
                    const SizedBox(height: 4),
                    Text(
                      _storeLat == null || _storeLng == null
                          ? 'Belum diatur. Tekan tombol di bawah saat Anda berada di toko agar pembeli dan '
                              'penerima bisa melihat jaraknya.'
                          : 'Tersimpan: ${_storeLat!.toStringAsFixed(6)}, ${_storeLng!.toStringAsFixed(6)}',
                      style: AppText.caption,
                    ),
                    const SizedBox(height: 10),
                    ShButton(
                      label: 'Pakai Lokasi Saat Ini sebagai Lokasi Toko',
                      icon: Icons.my_location_rounded,
                      variant: ShButtonVariant.outline,
                      small: true,
                      block: true,
                      loading: _locating,
                      onPressed: _useCurrentLocation,
                    ),
                  ],
                ),
              ),
            ],
            if (_isBen) ...[
              gap,
              ShTextField(
                label: 'Jumlah Anggota Keluarga',
                controller: _household,
                required: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: Validators.all([Validators.required(), Validators.minNumber(1), Validators.maxNumber(15)]),
              ),
            ],
            gap,
            ShTextField(label: 'Catatan / Bio Singkat', controller: _bio, maxLines: 3, minLines: 3),
            const SizedBox(height: 20),
            ShButton(label: 'Simpan Perubahan', block: true, loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

/// DON-19 / UMKM-14 / PEN-15 — Pengaturan.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStoreProvider.select((d) => d.settings));
    final store = ref.read(appStoreProvider.notifier);

    Widget toggleRow(
      String title,
      String sub,
      bool value,
      AppSettings Function(AppSettings) flip, {
      VoidCallback? onTurnedOn,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.bodySm.w700),
                Text(sub, style: AppText.caption),
              ],
            ),
          ),
          ShToggle(
            value: value,
            onChanged: (_) {
              store.updateSettings(flip);
              showShToast(context, 'Pengaturan diperbarui.');
              if (!value) onTurnedOn?.call();
            },
          ),
        ],
      ),
    );

    Widget link(String title, String route) =>
        MenuRow(icon: Icons.chevron_right_rounded, title: title, onTap: () => context.push(route));

    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(t, style: AppText.caption.w700),
    );

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Pengaturan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          label('PREFERENSI NOTIFIKASI'),
          MenuList(
            children: [
              toggleRow(
                'Notifikasi Push',
                'Terima info donasi & permintaan baru',
                s.pushNotifications,
                (s) => s.copyWith(pushNotifications: !s.pushNotifications),
                // Menyalakan juga meminta izin notifikasi perangkat (browser/Android).
                onTurnedOn: () => ref.read(systemNotificationsProvider).requestPermission(),
              ),
              toggleRow(
                'Status Penyaluran',
                'Pembaruan real-time proses makanan',
                s.donationUpdates,
                (s) => s.copyWith(donationUpdates: !s.donationUpdates),
              ),
              toggleRow(
                'Info Makanan Terdekat',
                'Pemberitahuan kuota baru dari UMKM sekitar',
                s.nearbyFoodAlerts,
                (s) => s.copyWith(nearbyFoodAlerts: !s.nearbyFoodAlerts),
              ),
              toggleRow(
                'Suara Notifikasi',
                'Bunyikan nada lonceng saat pesanan atau pesan masuk',
                s.notificationSound,
                (s) => s.copyWith(notificationSound: !s.notificationSound),
                onTurnedOn: () => ref.read(notificationSoundProvider).playGeneral(),
              ),
              MenuRow(
                icon: Icons.volume_up_outlined,
                title: 'Tes Suara Notifikasi',
                subtitle: 'Putar contoh nada pesanan & pesan masuk',
                onTap: () {
                  ref.read(notificationSoundProvider).playOrder();
                  showShToast(context, 'Memutar contoh suara notifikasi...', ToastType.success);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          label('MATA UANG & TAMPILAN'),
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mata Uang Tampilan (Global Reach)', style: AppText.bodySm.w700),
                const SizedBox(height: 4),
                Text('Konversi harga otomatis untuk donatur lintas negara.', style: AppText.caption),
                const SizedBox(height: 10),
                ChipRow(
                  options: const ['IDR', 'USD', 'SGD', 'MYR'],
                  selected: s.currency,
                  onSelected: (c) {
                    store.setCurrency(c);
                    showShToast(context, 'Mata uang diubah ke $c.', ToastType.success);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          label('KEAMANAN, INFORMASI & LEGAL'),
          MenuList(
            children: [
              link('Pusat Bantuan & FAQ', '/help'),
              link('Kebijakan & Pengajuan Retur', '/return-policy'),
              link('Tentang Shareasa', '/about'),
              link('Syarat & Ketentuan', '/terms'),
              link('Kebijakan Privasi (SSL & RLS)', '/privacy'),
            ],
          ),
          // Reset hanya untuk data contoh — tidak tampil saat data server aktif.
          if (!ref.watch(syncEnabledProvider)) ...[
            const SizedBox(height: 16),
            ShCard(
              soft: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Data Contoh', style: AppText.bodySm.w700),
                  const SizedBox(height: 4),
                  Text(
                    'Kembalikan seluruh data contoh (donasi, produk UMKM, permintaan) ke kondisi awal.',
                    style: AppText.caption,
                  ),
                  const SizedBox(height: 12),
                  ShButton(
                    label: 'Reset Data Demo',
                    variant: ShButtonVariant.outline,
                    small: true,
                    onPressed: () async {
                      final ok = await showShConfirm(
                        context,
                        title: 'Reset Data Contoh?',
                        message: 'Seluruh perubahan lokal akan dikembalikan ke data awal Shareasa.',
                        confirmLabel: 'Reset Sekarang',
                        danger: true,
                      );
                      if (!ok || !context.mounted) return;
                      store.resetDemo();
                      showShToast(context, 'Data contoh berhasil direset.', ToastType.success);
                      context.go('/home');
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          ShButton(
            label: 'Keluar dari Akun',
            icon: Icons.logout_rounded,
            variant: ShButtonVariant.danger,
            block: true,
            onPressed: () => confirmLogout(context, ref),
          ),
        ],
      ),
    );
  }
}
