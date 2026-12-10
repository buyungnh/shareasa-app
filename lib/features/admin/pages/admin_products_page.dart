import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';

/// ADMIN-02 — Kelola Produk & Stok Seluruh UMKM.
class AdminProductsPage extends ConsumerStatefulWidget {
  const AdminProductsPage({super.key});

  @override
  ConsumerState<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends ConsumerState<AdminProductsPage> {
  final _search = TextEditingController();
  bool _onlyLowStock = false;
  String _category = 'Semua';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openForm(BuildContext context, AppData data, [FoodProduct? editing]) {
    if (data.umkms.isEmpty) {
      showShToast(context, 'Belum ada mitra UMKM terdaftar.', ToastType.warning);
      return;
    }
    showShSheet<void>(
      context,
      title: editing == null ? 'Tambah Produk Baru (Admin)' : 'Edit Produk (Admin)',
      builder: (ctx) => _AdminProductForm(umkms: data.umkms, editing: editing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final q = _search.text.trim().toLowerCase();

    final list = data.products.where((p) {
      if (_onlyLowStock && p.stockAvailable > 5) return false;
      if (_category != 'Semua' && p.category != _category) return false;
      if (q.isEmpty) return true;
      final umkmName = data.umkmById(p.umkmId)?.name.toLowerCase() ?? '';
      return p.name.toLowerCase().contains(q) || umkmName.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Kelola Produk & Stok (${data.products.length})',
        back: false,
        dark: true,
        actions: [
          ShButton(
            label: '+ Tambah',
            variant: ShButtonVariant.accent,
            small: true,
            onPressed: () => _openForm(context, data),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSearchBar(
            controller: _search,
            hint: 'Cari nama produk atau UMKM...',
            onChanged: (_) => setState(() {}),
            onClear: () => setState(_search.clear),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ShChip(
                  label: 'Stok Menipis (≤ 5)',
                  active: _onlyLowStock,
                  onTap: () => setState(() => _onlyLowStock = !_onlyLowStock),
                ),
                const SizedBox(width: 6),
                for (final c in ['Semua', ...CatalogOptions.foodCategories]) ...[
                  ShChip(
                    label: c,
                    active: _category == c,
                    onTap: () => setState(() => _category = c),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const StateBox(
              icon: Icons.inventory_2_outlined,
              title: 'Tidak Ada Produk Cocok',
              message: 'Ubah kata kunci atau filter stok Anda.',
            )
          else
            for (final p in list) ...[
              ShCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FoodImage(p.image, width: 64, height: 64, radius: AppRadius.md),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(p.name, style: AppText.bodySm.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                  StatusBadge(
                                    p.isAvailable ? 'Aktif' : 'Nonaktif',
                                    tone: p.isAvailable ? BadgeTone.success : BadgeTone.neutral,
                                  ),
                                ],
                              ),
                              Text(data.umkmById(p.umkmId)?.name ?? '-', style: AppText.caption),
                              const SizedBox(height: 4),
                              Text(
                                '${formatRupiah(p.pricePerPortion)} · ${p.category} · ${p.dietary}',
                                style: AppText.micro.forest.w700,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    Row(
                      children: [
                        Text('Stok:', style: AppText.caption.w700),
                        const SizedBox(width: 8),
                        // Stepper mengecil di layar sempit agar tombol aksi tidak terdorong keluar.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ShStepper(
                                value: p.stockAvailable,
                                min: 0,
                                max: 999,
                                onChanged: (v) => store.adminUpdateProduct(p.copyWith(stockAvailable: v)),
                              ),
                            ),
                          ),
                        ),
                        ShIconButton(
                          icon: p.isAvailable ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          style: ShIconButtonStyle.soft,
                          iconSize: 18,
                          tooltip: p.isAvailable ? 'Nonaktifkan' : 'Aktifkan',
                          onTap: () => store.adminUpdateProduct(p.copyWith(isAvailable: !p.isAvailable)),
                        ),
                        const SizedBox(width: 6),
                        ShIconButton(
                          icon: Icons.edit_outlined,
                          style: ShIconButtonStyle.soft,
                          iconSize: 18,
                          tooltip: 'Edit Produk',
                          onTap: () => _openForm(context, data, p),
                        ),
                        const SizedBox(width: 6),
                        ShIconButton(
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.error,
                          style: ShIconButtonStyle.soft,
                          iconSize: 18,
                          tooltip: 'Hapus Produk',
                          onTap: () async {
                            final ok = await showShConfirm(
                              context,
                              title: 'Hapus Produk?',
                              message: 'Produk "${p.name}" akan dihapus permanen dari katalog.',
                              confirmLabel: 'Hapus',
                              danger: true,
                            );
                            if (ok) {
                              store.adminDeleteProduct(p.id);
                              if (context.mounted) showShToast(context, 'Produk dihapus.');
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _AdminProductForm extends ConsumerStatefulWidget {
  const _AdminProductForm({required this.umkms, this.editing});
  final List<Umkm> umkms;
  final FoodProduct? editing;

  @override
  ConsumerState<_AdminProductForm> createState() => _AdminProductFormState();
}

class _AdminProductFormState extends ConsumerState<_AdminProductForm> {
  final _formKey = GlobalKey<FormState>();
  late String _umkmId;
  late String _category;
  late String _dietary;
  late String _image;
  late final TextEditingController _name, _price, _stock, _video, _desc;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _umkmId = e?.umkmId ?? widget.umkms.first.id;
    if (!widget.umkms.any((u) => u.id == _umkmId)) _umkmId = widget.umkms.first.id;
    _category = CatalogOptions.foodCategories.contains(e?.category)
        ? e!.category
        : CatalogOptions.foodCategories.first;
    _dietary = CatalogOptions.dietary.contains(e?.dietary) ? e!.dietary : CatalogOptions.dietary.first;
    _image = e?.image ?? CatalogOptions.foodImages.keys.first;
    _name = TextEditingController(text: e?.name ?? '');
    _price = TextEditingController(text: e != null ? '${e.pricePerPortion}' : '18000');
    _stock = TextEditingController(text: e != null ? '${e.stockAvailable}' : '20');
    _video = TextEditingController(text: e?.videoUrl ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _stock, _video, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final price = int.tryParse(_price.text) ?? 15000;
    final stock = int.tryParse(_stock.text) ?? 10;
    final store = ref.read(appStoreProvider.notifier);
    if (widget.editing == null) {
      store.adminAddProduct(
        FoodProduct(
          id: 'new',
          umkmId: _umkmId,
          name: _name.text.trim(),
          category: _category,
          dietary: _dietary,
          pricePerPortion: price,
          stockAvailable: stock,
          dailyQuota: max(20, stock),
          targetPortions: max(20, stock),
          cookingTime: '09.00 WIB',
          expiryTime: '18.00 WIB',
          pickupWindow: '10.30 – 17.30 WIB',
          description: _desc.text.trim(),
          image: _image,
          videoUrl: _video.text.trim(),
        ),
      );
      showShToast(context, 'Produk baru ditambahkan ke katalog.', ToastType.success);
    } else {
      store.adminUpdateProduct(
        widget.editing!.copyWith(
          name: _name.text.trim(),
          category: _category,
          dietary: _dietary,
          pricePerPortion: price,
          stockAvailable: stock,
          description: _desc.text.trim(),
          image: _image,
          videoUrl: _video.text.trim(),
        ),
      );
      showShToast(context, 'Produk berhasil diperbarui.', ToastType.success);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.editing == null) ...[
            ShDropdown<String>(
              label: 'Mitra UMKM',
              value: _umkmId,
              items: [for (final u in widget.umkms) u.id],
              itemLabel: (id) => widget.umkms.firstWhere((u) => u.id == id).name,
              onChanged: (v) => setState(() => _umkmId = v),
            ),
            const SizedBox(height: 12),
          ],
          ShTextField(
            label: 'Nama Produk',
            controller: _name,
            required: true,
            validator: Validators.required(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ShDropdown<String>(
                  label: 'Kategori',
                  value: _category,
                  items: CatalogOptions.foodCategories,
                  onChanged: (v) => setState(() => _category = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ShDropdown<String>(
                  label: 'Label Diet',
                  value: _dietary,
                  items: CatalogOptions.dietary,
                  onChanged: (v) => setState(() => _dietary = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ShTextField(
                  label: 'Harga / Porsi (Rp)',
                  controller: _price,
                  required: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: Validators.all([Validators.required(), Validators.minNumber(1000)]),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ShTextField(
                  label: 'Stok Tersedia',
                  controller: _stock,
                  required: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: Validators.all([Validators.required(), Validators.minNumber(0)]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ShDropdown<String>(
            label: 'Foto Paket',
            value: CatalogOptions.foodImages.containsKey(_image) ? _image : CatalogOptions.foodImages.keys.first,
            items: CatalogOptions.foodImages.keys.toList(),
            itemLabel: (k) => CatalogOptions.foodImages[k] ?? k,
            onChanged: (v) => setState(() => _image = v),
          ),
          const SizedBox(height: 12),
          ShTextField(label: 'URL Video Dapur (Opsional)', controller: _video, hint: 'https://youtube.com/...'),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Deskripsi Produk',
            controller: _desc,
            maxLines: 3,
            minLines: 3,
            validator: Validators.required(),
          ),
          const SizedBox(height: 16),
          ShButton(
            label: widget.editing == null ? 'Simpan Produk Baru' : 'Simpan Perubahan',
            block: true,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
