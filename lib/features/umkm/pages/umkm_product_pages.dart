import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';

/// UMKM-02 — Katalog Produk UMKM.
class UmkmProductsPage extends ConsumerStatefulWidget {
  const UmkmProductsPage({super.key});

  @override
  ConsumerState<UmkmProductsPage> createState() => _UmkmProductsPageState();
}

class _UmkmProductsPageState extends ConsumerState<UmkmProductsPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final q = _search.text.trim().toLowerCase();
    final list = data
        .productsOfUmkm(data.myUmkmId)
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.category.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Katalog Produk UMKM',
        back: false,
        actions: [
          ShButton(
            label: 'Tambah',
            icon: Icons.add_rounded,
            small: true,
            onPressed: () => context.push('/umkm/products/add'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: ShSearchBar(
                  controller: _search,
                  hint: 'Cari menu Anda...',
                  onChanged: (_) => setState(() {}),
                  onClear: () => setState(_search.clear),
                ),
              ),
              const SizedBox(width: 8),
              ShButton(
                label: 'Stok',
                variant: ShButtonVariant.secondary,
                small: true,
                onPressed: () => context.push('/umkm/availability'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            StateBox(
              icon: Icons.inventory_2_outlined,
              title: q.isEmpty ? 'Belum Ada Produk' : 'Menu Tidak Ditemukan',
              message: q.isEmpty
                  ? 'Tambahkan menu makanan pertama Anda untuk mulai menerima donasi.'
                  : 'Coba kata kunci lain.',
              actionLabel: q.isEmpty ? 'Tambah Produk' : null,
              onAction: () => context.push('/umkm/products/add'),
            )
          else
            for (final food in list) ...[
              FoodListCard(
                food: food,
                umkm: data.umkmById(food.umkmId),
                mode: FoodListMode.umkm,
                onTap: () => context.push('/umkm/products/${food.id}'),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

/// UMKM-03 (tambah) & UMKM-04 (edit + hapus).
class UmkmProductFormPage extends ConsumerStatefulWidget {
  const UmkmProductFormPage({super.key, this.productId});

  /// `null` → tambah produk baru.
  final String? productId;

  @override
  ConsumerState<UmkmProductFormPage> createState() => _UmkmProductFormPageState();
}

class _UmkmProductFormPageState extends ConsumerState<UmkmProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final FoodProduct _base;
  late final TextEditingController _name, _price, _stock, _weight, _cook, _expiry, _pickup, _desc;
  late String _category, _dietary, _image;
  bool _missing = false;
  bool _pickingPhoto = false;

  bool get _isEdit => widget.productId != null;
  bool get _isCustomPhoto => _image.isNotEmpty && !CatalogOptions.foodImages.containsKey(_image);
  String get _selectedIllustration =>
      CatalogOptions.foodImages.containsKey(_image) ? _image : CatalogOptions.foodImages.keys.first;

  @override
  void initState() {
    super.initState();
    final existing = _isEdit ? ref.read(appStoreProvider).foodById(widget.productId) : null;
    _missing = _isEdit && existing == null;
    _base = existing ??
        const FoodProduct(
          id: '',
          umkmId: '',
          name: '',
          pricePerPortion: 15000,
          stockAvailable: 10,
          cookingTime: '09.00 WIB',
          expiryTime: '17.00 WIB',
          pickupWindow: '11.00 – 16.30 WIB',
        );
    _name = TextEditingController(text: _base.name);
    _price = TextEditingController(text: '${_base.pricePerPortion}');
    _stock = TextEditingController(text: '${_base.stockAvailable}');
    _weight = TextEditingController(text: '${_base.weightGrams}');
    _cook = TextEditingController(text: _base.cookingTime);
    _expiry = TextEditingController(text: _base.expiryTime);
    _pickup = TextEditingController(text: _base.pickupWindow);
    _desc = TextEditingController(text: _base.description);
    _category = CatalogOptions.foodCategories.contains(_base.category) ? _base.category : 'Nasi Box';
    _dietary = CatalogOptions.dietary.contains(_base.dietary) ? _base.dietary : 'Halal';
    _image = _base.image;
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _stock, _weight, _cook, _expiry, _pickup, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _pickingPhoto = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 82,
      );
      if (file != null && mounted) {
        setState(() => _image = file.path);
        showShToast(context, 'Foto produk dipilih. Simpan produk untuk mengunggah.', ToastType.success);
      }
    } catch (_) {
      if (mounted) {
        showShToast(context, 'Tidak dapat membuka kamera/galeri.', ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = ref.read(appStoreProvider.notifier);
    FoodProduct apply(FoodProduct p) => p.copyWith(
          name: _name.text.trim(),
          category: _category,
          dietary: _dietary,
          pricePerPortion: int.parse(_price.text),
          stockAvailable: int.parse(_stock.text),
          weightGrams: int.parse(_weight.text),
          cookingTime: _cook.text.trim(),
          expiryTime: _expiry.text.trim(),
          pickupWindow: _pickup.text.trim(),
          image: _image,
          galleryImages: _image == p.image ? null : (_isCustomPhoto ? [_image] : const []),
          description: _desc.text.trim(),
        );
    if (_isEdit) {
      store.updateProduct(_base.id, apply);
      showShToast(context, 'Produk berhasil diperbarui!', ToastType.success);
      context.pop();
    } else {
      store.addProduct(apply(_base));
      showShToast(context, 'Produk baru ditambahkan ke katalog!', ToastType.success);
      context.pop();
    }
  }

  Future<void> _delete() async {
    final ok = await showShConfirm(
      context,
      title: 'Hapus Produk Ini?',
      message: '"${_base.name}" akan dihapus dari katalog UMKM Anda.',
      confirmLabel: 'Ya, Hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    ref.read(appStoreProvider.notifier).deleteProduct(_base.id);
    showShToast(context, 'Produk berhasil dihapus.');
    context.go('/umkm/products');
  }

  @override
  Widget build(BuildContext context) {
    if (_missing) {
      return const NotFoundScaffold(
        title: 'Edit Produk',
        heading: 'Produk Tidak Ditemukan',
        message: 'Menu yang dipilih tidak tersedia.',
        actionLabel: 'Kembali',
        actionRoute: '/umkm/products',
      );
    }
    const gap = SizedBox(height: 12);
    final digits = [FilteringTextInputFormatter.digitsOnly];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: _isEdit ? 'Edit Produk Makanan' : 'Tambah Produk Baru'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            ShTextField(
              label: 'Nama Produk Makanan',
              controller: _name,
              hint: 'Contoh: Paket Nasi Rendang Komplit',
              required: true,
              validator: Validators.all([Validators.required(), Validators.minLength(3)]),
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ShDropdown<String>(
                    label: 'Kategori',
                    value: _category,
                    items: CatalogOptions.foodCategories,
                    onChanged: (v) => setState(() => _category = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ShDropdown<String>(
                    label: 'Label',
                    value: _dietary,
                    items: CatalogOptions.dietary,
                    onChanged: (v) => setState(() => _dietary = v),
                  ),
                ),
              ],
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ShTextField(
                    label: 'Harga / Porsi (Rp)',
                    controller: _price,
                    required: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    validator: Validators.all([
                      Validators.required(),
                      Validators.minNumber(5000, 'Harga minimal Rp 5.000.'),
                    ]),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ShTextField(
                    label: 'Stok Tersedia',
                    controller: _stock,
                    required: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    validator: Validators.all([
                      Validators.required(),
                      Validators.minNumber(0),
                      Validators.maxNumber(200),
                    ]),
                  ),
                ),
              ],
            ),
            gap,
            ShTextField(
              label: 'Berat per Porsi (gram)',
              controller: _weight,
              required: true,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              helper: 'Dipakai menghitung ongkir (gratis berat s.d. 5 kg per pesanan).',
              validator: Validators.all([
                Validators.required(),
                Validators.minNumber(50, 'Berat minimal 50 gram.'),
                Validators.maxNumber(5000, 'Berat maksimal 5.000 gram per porsi.'),
              ]),
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ShTextField(
                    label: 'Waktu Masak',
                    controller: _cook,
                    required: true,
                    validator: Validators.required(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ShTextField(
                    label: 'Batas Layak',
                    controller: _expiry,
                    required: true,
                    validator: Validators.required(),
                  ),
                ),
              ],
            ),
            gap,
            ShTextField(
              label: 'Slot Pengambilan',
              controller: _pickup,
              required: true,
              validator: Validators.required(),
            ),
            gap,
            ShCard(
              soft: true,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Foto Produk', style: AppText.bodySm.w700),
                  const SizedBox(height: 2),
                  Text(
                    'Unggah foto asli makanan dari galeri/kamera, atau pilih ilustrasi bawaan.',
                    style: AppText.caption,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 160,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        FoodImage(_image, height: 160, radius: AppRadius.md, fit: BoxFit.cover),
                        if (_isCustomPhoto)
                          const Positioned(
                            top: 8,
                            left: 8,
                            child: StatusBadge('Foto Produk', tone: BadgeTone.white),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ShButton(
                        label: _isCustomPhoto ? 'Ganti dari Galeri' : 'Pilih dari Galeri',
                        icon: Icons.photo_library_outlined,
                        variant: ShButtonVariant.outline,
                        small: true,
                        loading: _pickingPhoto,
                        onPressed: () => _pickPhoto(ImageSource.gallery),
                      ),
                      ShButton(
                        label: 'Kamera',
                        icon: Icons.photo_camera_outlined,
                        variant: ShButtonVariant.outline,
                        small: true,
                        loading: _pickingPhoto,
                        onPressed: () => _pickPhoto(ImageSource.camera),
                      ),
                      if (_isCustomPhoto)
                        ShButton(
                          label: 'Hapus Foto',
                          icon: Icons.delete_outline_rounded,
                          variant: ShButtonVariant.ghost,
                          small: true,
                          onPressed: () => setState(() => _image = CatalogOptions.foodImages.keys.first),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ShDropdown<String>(
                    label: 'Atau Pilih Ilustrasi Bawaan',
                    value: _selectedIllustration,
                    items: CatalogOptions.foodImages.keys.toList(),
                    itemLabel: (k) => CatalogOptions.foodImages[k]!,
                    onChanged: (v) => setState(() => _image = v),
                  ),
                ],
              ),
            ),
            gap,
            ShTextField(
              label: 'Deskripsi Komposisi',
              controller: _desc,
              hint: 'Jelaskan isi paket makanan dan bahan utama...',
              required: true,
              maxLines: 3,
              minLines: 3,
              validator: Validators.all([Validators.required(), Validators.minLength(8)]),
            ),
            const SizedBox(height: 20),
            ShButton(
              label: _isEdit ? 'Simpan Perubahan Produk' : 'Simpan Produk Baru',
              block: true,
              onPressed: _save,
            ),
            if (_isEdit) ...[
              const SizedBox(height: 8),
              ShButton(
                label: 'Hapus Produk',
                icon: Icons.delete_outline_rounded,
                variant: ShButtonVariant.danger,
                block: true,
                onPressed: _delete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// UMKM-05 — Detail Produk.
class UmkmProductDetailPage extends ConsumerWidget {
  const UmkmProductDetailPage({super.key, required this.productId});
  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final food = ref.watch(appStoreProvider.select((s) => s.foodById(productId)));
    if (food == null) {
      return const NotFoundScaffold(
        title: 'Detail Produk',
        heading: 'Produk Tidak Ditemukan',
        message: 'Produk tidak tersedia.',
        actionLabel: 'Ke Katalog',
        actionRoute: '/umkm/products',
        icon: Icons.inventory_2_outlined,
      );
    }
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Detail Produk',
        actions: [
          ShIconButton(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            iconSize: 19,
            onTap: () => context.push('/umkm/products/${food.id}/edit'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          FoodImage(food.image, height: 190, background: AppColors.cream100),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusBadge(
                            food.isAvailable ? 'Aktif di Etalase' : 'Disembunyikan',
                            tone: food.isAvailable ? BadgeTone.success : BadgeTone.neutral,
                          ),
                          const SizedBox(height: 8),
                          Text(food.name, style: AppText.title),
                        ],
                      ),
                    ),
                    Text(formatRupiah(food.pricePerPortion), style: AppText.section.forest.num),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: KpiCard(label: 'Stok Siap Ambil', value: '${food.stockAvailable} Porsi')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KpiCard(
                        label: 'Didanai Donatur',
                        value: '${food.fundedPortions}/${food.targetPortions}',
                        valueColor: AppColors.orange600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(food.description, style: AppText.bodySm.secondary),
                      const Divider(height: 24),
                      KvRow(label: 'Kategori', value: '${food.category} · ${food.dietary}'),
                      KvRow(label: 'Waktu Masak', value: food.cookingTime),
                      KvRow(label: 'Batas Konsumsi', value: food.expiryTime),
                      KvRow(label: 'Slot Pengambilan', value: food.pickupWindow, last: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ShButton(
                        label: 'Edit Produk',
                        block: true,
                        onPressed: () => context.push('/umkm/products/${food.id}/edit'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ShButton(
                        label: 'Atur Stok',
                        variant: ShButtonVariant.secondary,
                        block: true,
                        onPressed: () => context.push('/umkm/availability'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// UMKM-06 — Ketersediaan & Stok (toggle aktif + stepper stok).
class UmkmAvailabilityPage extends ConsumerWidget {
  const UmkmAvailabilityPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final list = data.productsOfUmkm(data.myUmkmId);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Ketersediaan & Stok'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Text(
            'Aktifkan menu dan sesuaikan jumlah porsi yang tersedia untuk Donatur maupun Penerima hari ini.',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            StateBox(
              icon: Icons.inventory_2_outlined,
              title: 'Belum Ada Produk',
              message: 'Tambahkan produk terlebih dahulu.',
              actionLabel: 'Tambah Produk',
              onAction: () => context.push('/umkm/products/add'),
            ),
          for (final food in list) ...[
            ShCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(food.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('${food.category} · ${food.pickupWindow}', style: AppText.caption),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ShToggle(
                        value: food.isAvailable,
                        onChanged: (_) {
                          store.toggleAvailability(food.id);
                          showShToast(context, 'Status ketersediaan diperbarui.');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      StatusBadge(
                        !food.isAvailable
                            ? 'Nonaktif'
                            : food.stockAvailable > 0
                                ? 'Tersedia'
                                : 'Stok Habis',
                        tone: food.isAvailable && food.stockAvailable > 0 ? BadgeTone.success : BadgeTone.neutral,
                      ),
                      const Spacer(),
                      ShStepper(
                        value: food.stockAvailable,
                        min: 0,
                        max: 999,
                        onChanged: (v) => store.adjustStock(food.id, v - food.stockAvailable),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
