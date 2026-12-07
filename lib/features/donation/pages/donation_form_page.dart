import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../directory/pages/directory_pages.dart';

const scheduleOptions = ['Hari Ini, 12.00 WIB', 'Hari Ini, 16.00 WIB', 'Besok, 11.30 WIB', 'Jumat Berkah, 11.00 WIB'];
const donationPaymentMethods = ['QRIS', 'BCA Virtual Account', 'GoPay', 'Mandiri Virtual Account'];

/// DON-05 — Buat Donasi Makanan. Donatur hanya membeli (sponsor) paket makanan dari
/// mitra UMKM; pilihan donasi makanan buatan sendiri sengaja tidak disediakan.
class DonationFormPage extends ConsumerStatefulWidget {
  const DonationFormPage({super.key});

  @override
  ConsumerState<DonationFormPage> createState() => _DonationFormPageState();
}

class _DonationFormPageState extends ConsumerState<DonationFormPage> {
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: ref.read(appStoreProvider).donationDraft.note);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit(FoodProduct selected) {
    ref.read(appStoreProvider.notifier).updateDonationDraft(
          (d) => d.copyWith(
            // Selalu sponsor paket UMKM (draf lama bermode donasi langsung ikut dialihkan).
            mode: DonationMode.umkmSponsor,
            foodId: selected.id,
            note: _note.text.trim(),
          ),
        );
    context.push('/donor/donate/summary');
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final draft = data.donationDraft;
    // Paket dari UMKM di kota donatur.
    final foods = data.productsIn(data.profileOf(AppRole.donor).city).where((p) => p.isAvailable).toList();
    final selected = foods.where((f) => f.id == draft.foodId).firstOrNull ?? (foods.isEmpty ? null : foods.first);
    final total = (selected?.pricePerPortion ?? 0) * draft.portions;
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
          ShDropdown<String>(
            label: 'Jadwal Penyaluran',
            value: draft.scheduledDate,
            items: scheduleOptions,
            onChanged: (v) => store.updateDonationDraft((d) => d.copyWith(scheduledDate: v)),
          ),
          gap,
          const ShFieldLabel('Metode Pembayaran (Simulasi)'),
          const SizedBox(height: 8),
          for (final pm in donationPaymentMethods) ...[
            OptionCard(
              selected: draft.paymentMethod == pm,
              leading: const IconBox(
                icon: Icons.account_balance_wallet_outlined,
                size: 32,
                iconSize: 16,
              ),
              title: pm,
              onTap: () => store.updateDonationDraft((d) => d.copyWith(paymentMethod: pm)),
            ),
            const SizedBox(height: 8),
          ],
          gap,
          ShTextField(
            label: 'Catatan / Pesan Kebaikan (Opsional)',
            controller: _note,
            hint: 'Contoh: Semoga bermanfaat untuk warga sekitar.',
            maxLines: 3,
            minLines: 3,
          ),
          const SizedBox(height: 20),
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
