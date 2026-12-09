import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/payment_simulation.dart';
import '../../directory/pages/directory_pages.dart';
import 'donation_form_page.dart';

/// DON-CART — Keranjang & Checkout Multi-Paket (Alamat, Ongkir, Voucher, Gateway/E-Wallet/COD).
class CartPage extends ConsumerStatefulWidget {
  const CartPage({super.key});

  @override
  ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends ConsumerState<CartPage> {
  final _addressCtrl = TextEditingController();
  final _voucherCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _courierId = CourierOption.options.first.id;
  String _paymentMethod = donationPaymentMethods.first;
  String _scheduledDate = scheduleOptions.first;
  String _targetRecipientId = '';
  String _appliedVoucherCode = '';
  String _paymentProofPath = '';
  String _paymentNote = '';
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    final prof = ref.read(appStoreProvider).profileOf(AppRole.donor);
    _addressCtrl.text = prof.address;
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _voucherCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _applyVoucher(int subtotal) {
    final code = _voucherCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _appliedVoucherCode = '');
      return;
    }
    final v = ref.read(appStoreProvider).voucherByCode(code);
    if (v == null) {
      showShToast(context, 'Kode voucher "$code" tidak ditemukan atau sudah habis.', ToastType.error);
      return;
    }
    if (subtotal < v.minOrder) {
      showShToast(context, 'Minimal belanja untuk voucher ${v.code} adalah ${formatRupiah(v.minOrder)}.', ToastType.warning);
      return;
    }
    setState(() {
      _appliedVoucherCode = v.code;
      _voucherCtrl.text = v.code;
    });
    showShToast(context, 'Voucher ${v.code} berhasil diterapkan!', ToastType.success);
  }

  Future<void> _checkout() async {
    final data = ref.read(appStoreProvider);
    if (data.cart.isEmpty) return;
    if (_addressCtrl.text.trim().isEmpty && _targetRecipientId.isEmpty) {
      showShToast(context, 'Isi alamat penyaluran atau pilih lembaga tujuan.', ToastType.warning);
      return;
    }
    ref.read(appStoreProvider.notifier).trackEvent('checkout_start', pagePath: '/donor/cart');
    setState(() => _processing = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    final created = ref.read(appStoreProvider.notifier).checkoutCart(
          deliveryAddress: _addressCtrl.text.trim(),
          courierId: _courierId,
          paymentMethod: _paymentMethod,
          scheduledDate: _scheduledDate,
          voucherCode: _appliedVoucherCode,
          targetRecipientId: _targetRecipientId,
          note: _noteCtrl.text.trim(),
          paymentProofPath: _paymentProofPath,
          paymentNote: _paymentNote,
        );
    setState(() {
      _processing = false;
      _paymentProofPath = '';
      _paymentNote = '';
    });
    if (created.isEmpty) return;
    showShToast(
      context,
      created.first.hasPaymentProof
          ? '${created.length} pesanan & bukti pembayaran dikirim ke Panel Admin (${created.first.trackingNumber}).'
          : '${created.length} pesanan donasi berhasil dibuat (${created.first.trackingNumber}).',
      ToastType.success,
    );
    context.go('/donor/donation/${created.first.id}/status');
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final currency = data.settings.currency;
    final items = data.cart;

    final subtotal = items.fold<int>(0, (s, item) {
      final f = data.foodById(item.productId);
      return s + (f?.pricePerPortion ?? 0) * item.portions;
    });
    final courier = CourierOption.byId(_courierId);
    final voucher = _appliedVoucherCode.isEmpty ? null : data.voucherByCode(_appliedVoucherCode);
    final discount = voucher?.calculateDiscount(subtotal, courier.fee) ?? 0;
    final grandTotal = max(0, subtotal - discount + courier.fee);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Keranjang & Checkout (${data.cartPortionsCount})',
        actions: [
          if (items.isNotEmpty)
            ShTextLink(
              'Kosongkan',
              color: AppColors.error,
              style: AppText.caption,
              onTap: () {
                store.clearCart();
                showShToast(context, 'Keranjang dikosongkan.');
              },
            ),
        ],
      ),
      body: items.isEmpty
          ? SingleChildScrollView(
              child: StateBox(
                icon: Icons.shopping_bag_outlined,
                title: 'Keranjang Donasi Kosong',
                message: 'Tambahkan beberapa paket makanan dari katalog UMKM untuk checkout sekaligus.',
                actionLabel: 'Jelajahi Katalog',
                onAction: () => context.go('/donor/discover'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Text('Daftar Paket (${items.length} menu)', style: AppText.section),
                const SizedBox(height: 10),
                for (final item in items) ...[
                  if (data.foodById(item.productId) case final food?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ShCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FoodImage(food.image, width: 64, height: 64, radius: AppRadius.md),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(food.name, style: AppText.bodySm.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                                        onPressed: () => store.removeFromCart(food.id),
                                      ),
                                    ],
                                  ),
                                  Text(data.umkmById(food.umkmId)?.name ?? '', style: AppText.micro.muted),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${formatCurrency(food.pricePerPortion * item.portions, currency)}',
                                          style: AppText.bodySm.w800.forest.num,
                                        ),
                                      ),
                                      ShStepper(
                                        value: item.portions,
                                        min: 1,
                                        max: 100,
                                        onChanged: (v) => store.updateCartQty(food.id, v),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                Text('Alamat & Tujuan Penyaluran', style: AppText.section),
                const SizedBox(height: 10),
                RecipientTargetField(
                  selectedId: _targetRecipientId,
                  onChanged: (id) => setState(() => _targetRecipientId = id),
                ),
                const SizedBox(height: 10),
                ShTextField(
                  label: 'Alamat Penyaluran / Pengiriman Lengkap',
                  controller: _addressCtrl,
                  hint: 'Jalan, Kecamatan, Kota, atau Negara tujuan',
                  maxLines: 2,
                  minLines: 2,
                ),
                const SizedBox(height: 12),
                ShDropdown<String>(
                  label: 'Jadwal Penyaluran',
                  value: _scheduledDate,
                  items: scheduleOptions,
                  onChanged: (v) => setState(() => _scheduledDate = v),
                ),
                const SizedBox(height: 16),
                Text('Pilihan Kurir & Ongkos Kirim', style: AppText.section),
                const SizedBox(height: 10),
                for (final c in CourierOption.options) ...[
                  OptionCard(
                    selected: _courierId == c.id,
                    leading: IconBox(
                      icon: c.scope == 'Internasional'
                          ? Icons.flight_takeoff_rounded
                          : (c.fee == 0 ? Icons.volunteer_activism_outlined : Icons.local_shipping_outlined),
                      size: 34,
                      iconSize: 17,
                    ),
                    title: '${c.name} · ${c.fee == 0 ? 'Gratis' : formatCurrency(c.fee, currency)}',
                    subtitle: '${c.service} (${c.scope}) · ${c.eta}',
                    onTap: () => setState(() => _courierId = c.id),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
                Text('Voucher & Pemasaran Promo', style: AppText.section),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: ShTextField(
                        label: 'Kode Voucher',
                        controller: _voucherCtrl,
                        hint: 'Misal: BERBAGI10',
                      ),
                    ),
                    const SizedBox(width: 8),
                    ShButton(
                      label: 'Terapkan',
                      small: true,
                      onPressed: () => _applyVoucher(subtotal),
                    ),
                  ],
                ),
                if (data.vouchers.where((v) => v.isAvailable).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final v in data.vouchers.where((v) => v.isAvailable)) ...[
                          ShChip(
                            label: '${v.code} (${v.badgeText})',
                            active: _appliedVoucherCode == v.code,
                            onTap: () {
                              _voucherCtrl.text = v.code;
                              _applyVoucher(subtotal);
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('Metode Pembayaran (Sandbox · E-Wallet · COD)', style: AppText.section),
                const SizedBox(height: 10),
                for (final pm in donationPaymentMethods) ...[
                  OptionCard(
                    selected: _paymentMethod == pm,
                    leading: IconBox(
                      icon: pm.contains('COD')
                          ? Icons.payments_outlined
                          : (pm.contains('QRIS') ? Icons.qr_code_2_rounded : Icons.account_balance_wallet_outlined),
                      size: 32,
                      iconSize: 16,
                    ),
                    title: pm,
                    subtitle: pm.contains('COD')
                        ? 'Bayar tunai di tempat saat kurir/relawan serah terima'
                        : (pm.contains('GoPay') || pm.contains('OVO') || pm.contains('DANA')
                            ? 'E-Wallet Instan (Simulasi)'
                            : 'Payment Gateway Sandbox (Terenskripsi SSL)'),
                    onTap: () => setState(() => _paymentMethod = pm),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                PaymentSimulationCard(
                  method: _paymentMethod,
                  amount: grandTotal,
                  recipientLabel: 'Checkout Keranjang (${items.length} Paket)',
                ),
                const SizedBox(height: 12),
                PaymentProofPicker(
                  imagePath: _paymentProofPath,
                  note: _paymentNote,
                  onImageChanged: (v) => setState(() => _paymentProofPath = v),
                  onNoteChanged: (v) => _paymentNote = v,
                ),
                const SizedBox(height: 12),
                ShTextField(
                  label: 'Catatan Tambahan (Opsional)',
                  controller: _noteCtrl,
                  hint: 'Pesan untuk mitra UMKM & penerima manfaat...',
                  maxLines: 2,
                  minLines: 2,
                ),
                const SizedBox(height: 14),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Rincian Biaya Transparan', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      KvRow(label: 'Subtotal (${data.cartPortionsCount} Porsi)', value: formatCurrency(subtotal, currency)),
                      KvRow(
                        label: 'Ongkir (${courier.name})',
                        value: courier.fee == 0 ? 'Gratis (Rp 0)' : formatCurrency(courier.fee, currency),
                      ),
                      if (discount > 0)
                        KvRow(
                          label: 'Diskon Voucher ($_appliedVoucherCode)',
                          value: '-${formatCurrency(discount, currency)}',
                          valueStyle: AppText.bodySm.w700.success.num,
                        ),
                      KvRow(label: 'Biaya Layanan Platform', value: 'Rp 0', valueStyle: AppText.bodySm.w700.success),
                      KvRow(
                        label: 'Total Pembayaran',
                        value: formatCurrency(grandTotal, currency),
                        valueStyle: AppText.title.forest.num,
                        last: true,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.forest700),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Dilindungi enkripsi SSL/TLS & Garansi Retur Shareasa.',
                              style: AppText.micro.forest,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : StickyFooter(
              child: ShButton(
                label: 'Checkout Sekarang (${formatCurrency(grandTotal, currency)})',
                loading: _processing,
                block: true,
                onPressed: _checkout,
              ),
            ),
    );
  }
}
