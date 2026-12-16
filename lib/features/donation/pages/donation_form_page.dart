import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payment_breakdown.dart';
import '../../../shared/widgets/shipping_section.dart';
import '../../directory/pages/directory_pages.dart';

const scheduleOptions = ['Hari Ini, 12.00 WIB', 'Hari Ini, 16.00 WIB', 'Besok, 11.30 WIB', 'Jumat Berkah, 11.00 WIB'];
const donationPaymentMethods = ['QRIS'];

/// DON-05 — Buat Donasi Makanan. Donatur hanya membeli (sponsor) paket makanan dari
/// mitra UMKM; pilihan donasi makanan buatan sendiri sengaja tidak disediakan.
class DonationFormPage extends ConsumerStatefulWidget {
  const DonationFormPage({super.key});

  @override
  ConsumerState<DonationFormPage> createState() => _DonationFormPageState();
}

class _DonationFormPageState extends ConsumerState<DonationFormPage> {
  late final TextEditingController _note;
  late final TextEditingController _address;
  late final TextEditingController _voucher;

  @override
  void initState() {
    super.initState();
    final d = ref.read(appStoreProvider).donationDraft;
    final prof = ref.read(appStoreProvider).profileOf(AppRole.donor);
    _note = TextEditingController(text: d.note);
    _address = TextEditingController(text: d.deliveryAddress.isNotEmpty ? d.deliveryAddress : prof.address);
    _voucher = TextEditingController(text: d.voucherCode);
  }

  @override
  void dispose() {
    _note.dispose();
    _address.dispose();
    _voucher.dispose();
    super.dispose();
  }

  void _applyVoucher(int subtotal, int shipping) {
    final code = _voucher.text.trim().toUpperCase();
    final store = ref.read(appStoreProvider.notifier);
    if (code.isEmpty) {
      store.updateDonationDraft((d) => d.copyWith(voucherCode: '', discountAmount: 0));
      return;
    }
    final v = ref.read(appStoreProvider).voucherByCode(code);
    if (v == null) {
      showShToast(context, 'Voucher "$code" tidak valid atau habis.', ToastType.error);
      return;
    }
    if (subtotal < v.minOrder) {
      showShToast(context, 'Min. belanja untuk ${v.code} adalah ${formatRupiah(v.minOrder)}.', ToastType.warning);
      return;
    }
    final disc = v.calculateDiscount(subtotal, shipping);
    store.updateDonationDraft((d) => d.copyWith(voucherCode: v.code, discountAmount: disc));
    showShToast(context, 'Voucher ${v.code} diterapkan (-${formatRupiah(disc)}).', ToastType.success);
  }

  void _submit(FoodProduct selected) {
    final data = ref.read(appStoreProvider);
    final d = data.donationDraft;
    final shipment = _shipment(data, selected);
    if (shipment == null || !shipment.ready) {
      showShToast(context, shipment?.problem ?? 'Ongkir belum bisa dihitung.', ToastType.warning);
      return;
    }
    final subtotal = selected.pricePerPortion * d.portions;
    final v = data.voucherByCode(_voucher.text.trim());
    final discount = v?.calculateDiscount(subtotal, shipment.shippingFee) ?? 0;
    ref.read(appStoreProvider.notifier).updateDonationDraft(
          (d) => d.copyWith(
            // Selalu sponsor paket UMKM (draf lama bermode donasi langsung ikut dialihkan).
            mode: DonationMode.umkmSponsor,
            foodId: selected.id,
            deliveryAddress: _address.text.trim(),
            courierId: CourierOption.byId(d.courierId).id,
            shippingFee: shipment.shippingFee,
            serviceFee: shipment.serviceFee,
            distanceKm: shipment.quote?.distanceKm,
            paymentMethod: 'QRIS',
            voucherCode: v?.code ?? '',
            discountAmount: discount,
            note: _note.text.trim(),
          ),
        );
    context.push('/donor/donate/summary');
  }

  /// Ongkir paket terpilih (satu toko = satu pesanan) dari jarak & berat.
  ShipmentGroup? _shipment(AppData data, FoodProduct selected) {
    final d = data.donationDraft;
    return data
        .shipmentsFor(
          [CartItem(productId: selected.id, portions: d.portions.clamp(1, 100))],
          courierId: d.courierId,
          targetRecipientId: d.targetRecipientId,
        )
        .firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final draft = data.donationDraft;
    // Paket dari UMKM di kota donatur.
    final foods = data.productsIn(data.profileOf(AppRole.donor).city).where((p) => p.isAvailable && data.foodAcceptsOrders(p.id)).toList();
    final selected = foods.where((f) => f.id == draft.foodId).firstOrNull ?? (foods.isEmpty ? null : foods.first);
    final subtotal = (selected?.pricePerPortion ?? 0) * draft.portions;
    final shipment = selected == null ? null : _shipment(data, selected);
    final shipping = shipment?.shippingFee ?? 0;
    final serviceFee = shipment?.serviceFee ?? 0;
    final voucher = draft.voucherCode.isEmpty ? null : data.voucherByCode(draft.voucherCode);
    final discount = voucher?.calculateDiscount(subtotal, shipping) ?? 0;
    final charges = data.chargesFor(food: subtotal, shipping: shipping, adminFee: serviceFee, discount: discount);
    final total = charges.total;
    const gap = SizedBox(height: 12);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Buat Donasi Makanan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge('Sponsor Paket UMKM', icon: Icons.storefront_rounded),
          ),
          const SizedBox(height: 8),
          Text(
            'Pilih paket makanan dari mitra UMKM. Paket dimasak & disalurkan oleh UMKM ke penerima.',
            style: AppText.caption,
          ),
          const SizedBox(height: 16),
          if (selected == null)
            const StateBox(
              icon: Icons.inventory_2_outlined,
              title: 'Belum Ada Paket Aktif',
              message: 'Mitra UMKM belum membuka paket donasi hari ini.',
            )
          else ...[
            ShDropdown<String>(
              label: 'Pilih Paket Makanan UMKM',
              value: selected.id,
              items: [for (final f in foods) f.id],
              itemLabel: (id) {
                final f = data.foodById(id)!;
                return '${f.name} — ${data.umkmById(f.umkmId)?.name ?? ''} (${formatRupiah(f.pricePerPortion)})';
              },
              onChanged: (id) => store.updateDonationDraft((d) => d.copyWith(foodId: id)),
            ),
            gap,
            ShCard(
              soft: true,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Jumlah Porsi Donasi', style: AppText.bodySm.w700),
                        Text('${formatRupiah(selected.pricePerPortion)} / porsi', style: AppText.caption),
                      ],
                    ),
                  ),
                  ShStepper(
                    value: draft.portions.clamp(1, 100),
                    min: 1,
                    max: 100,
                    onChanged: (v) => store.updateDonationDraft((d) => d.copyWith(portions: v)),
                  ),
                ],
              ),
            ),
          ],
          gap,
          RecipientTargetField(
            selectedId: draft.targetRecipientId,
            onChanged: (id) => store.updateDonationDraft((d) => d.copyWith(targetRecipientId: id)),
          ),
          gap,
          ShTextField(
            label: 'Alamat Penyaluran / Pengiriman',
            controller: _address,
            hint: 'Jalan, Kecamatan, Kota, atau tujuan pengiriman',
            maxLines: 2,
            minLines: 2,
          ),
          gap,
          if (selected != null) ...[
            ShippingSection(
              items: [CartItem(productId: selected.id, portions: draft.portions.clamp(1, 100))],
              courierId: CourierOption.byId(draft.courierId).id,
              targetRecipientId: draft.targetRecipientId,
              onCourierChanged: (id) => store.updateDonationDraft((d) => d.copyWith(courierId: id)),
            ),
            gap,
          ],
          ShDropdown<String>(
            label: 'Jadwal Penyaluran',
            value: draft.scheduledDate,
            items: scheduleOptions,
            onChanged: (v) => store.updateDonationDraft((d) => d.copyWith(scheduledDate: v)),
          ),
          gap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: ShTextField(
                  label: 'Kode Voucher Promo (Opsional)',
                  controller: _voucher,
                  hint: 'Misal: BERBAGI10',
                ),
              ),
              const SizedBox(width: 8),
              ShButton(
                label: 'Pakai',
                variant: ShButtonVariant.secondary,
                small: true,
                onPressed: () => _applyVoucher(subtotal, shipping),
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
                      label: '${v.code} · ${v.badgeText}',
                      active: draft.voucherCode == v.code,
                      onTap: () {
                        _voucher.text = v.code;
                        _applyVoucher(subtotal, shipping);
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ],
          gap,
          const ShFieldLabel('Metode Pembayaran'),
          const SizedBox(height: 8),
          OptionCard(
            selected: true,
            leading: const IconBox(
              icon: Icons.qr_code_2_rounded,
              size: 32,
              iconSize: 16,
            ),
            title: 'QRIS',
            subtitle: 'Scan QRIS dari semua e-wallet & mobile banking',
            onTap: () => store.updateDonationDraft((d) => d.copyWith(paymentMethod: 'QRIS')),
          ),
          const SizedBox(height: 8),
          gap,
          ShTextField(
            label: 'Catatan / Pesan Kebaikan (Opsional)',
            controller: _note,
            hint: 'Contoh: Semoga bermanfaat untuk warga sekitar.',
            maxLines: 3,
            minLines: 3,
          ),
          const SizedBox(height: 20),
          if (selected != null) ...[
            ShCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Rincian Pembayaran', style: AppText.cardTitle),
                  const SizedBox(height: 8),
                  PaymentBreakdown(
                    charges: charges,
                    foodLabel: 'Harga Makanan (${draft.portions} × ${formatRupiah(selected.pricePerPortion)})',
                    shippingLabel: 'Ongkir (${CourierOption.byId(draft.courierId).tariff.name})',
                    shippingPending: shipment == null || !shipment.ready,
                    voucherCode: draft.voucherCode,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          ShButton(
            label: 'Lanjut ke Ringkasan (${formatRupiah(total)})',
            block: true,
            onPressed: selected == null ? null : () => _submit(selected),
          ),
        ],
      ),
    );
  }
}
