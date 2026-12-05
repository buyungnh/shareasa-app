import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../directory/pages/directory_pages.dart';

const scheduleOptions = ['Hari Ini, 12.00 WIB', 'Hari Ini, 16.00 WIB', 'Besok, 11.30 WIB', 'Jumat Berkah, 11.00 WIB'];
const donationPaymentMethods = ['QRIS', 'BCA Virtual Account', 'GoPay', 'Mandiri Virtual Account'];

/// DON-05 — Buat Donasi Makanan (Sponsor Paket UMKM / Donasi Makanan Sendiri).
class DonationFormPage extends ConsumerStatefulWidget {
  const DonationFormPage({super.key});

  @override
  ConsumerState<DonationFormPage> createState() => _DonationFormPageState();
}

class _DonationFormPageState extends ConsumerState<DonationFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _foodName, _portions, _cook, _expiry, _address, _note;

  @override
  void initState() {
    super.initState();
    final d = ref.read(appStoreProvider).donationDraft;
    _foodName = TextEditingController(text: d.customFoodName);
    _portions = TextEditingController(text: '${d.portions}');
    _cook = TextEditingController(text: d.customCookingTime);
    _expiry = TextEditingController(text: d.customExpiryTime);
    _address = TextEditingController(
      text: d.customPickupAddress.isNotEmpty
          ? d.customPickupAddress
          : ref.read(appStoreProvider).profileOf(AppRole.donor).address,
    );
    _note = TextEditingController(text: d.note);
  }

  @override
  void dispose() {
    for (final c in [_foodName, _portions, _cook, _expiry, _address, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime(TextEditingController c) async {
    final parts = c.text.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 10,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final t = await showTimePicker(context: context, initialTime: initial);
    if (t != null) {
      c.text = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    }
  }

  void _submit(bool isDirect) {
    if (!_formKey.currentState!.validate()) return;
    final store = ref.read(appStoreProvider.notifier);
    store.updateDonationDraft(
      (d) => d.copyWith(
        note: _note.text.trim(),
        customFoodName: isDirect ? _foodName.text.trim() : null,
        portions: isDirect ? int.tryParse(_portions.text) : null,
        customCookingTime: isDirect ? _cook.text : null,
        customExpiryTime: isDirect ? _expiry.text : null,
        customPickupAddress: isDirect ? _address.text.trim() : null,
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
    final selected = data.foodById(draft.foodId) ?? (foods.isEmpty ? null : foods.first);
    final isDirect = draft.mode == DonationMode.directFood;
    final total = isDirect ? 0 : (selected?.pricePerPortion ?? 0) * draft.portions;
    const gap = SizedBox(height: 12);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Buat Donasi Makanan'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            ShSegmented(
              options: const ['Sponsor Paket UMKM', 'Donasi Makanan Sendiri'],
              index: isDirect ? 1 : 0,
              onChanged: (i) => store.updateDonationDraft(
                (d) => d.copyWith(mode: i == 1 ? DonationMode.directFood : DonationMode.umkmSponsor),
              ),
            ),
            const SizedBox(height: 16),
            if (!isDirect) ...[
              if (foods.isEmpty)
                const StateBox(
                  icon: Icons.inventory_2_outlined,
                  title: 'Belum Ada Paket Aktif',
                  message: 'Mitra UMKM belum membuka paket donasi hari ini.',
                )
              else ...[
                ShDropdown<String>(
                  label: 'Pilih Paket Makanan UMKM',
                  value: selected!.id,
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
            ] else ...[
              Row(
                children: [
                  for (final diet in CatalogOptions.dietary) ...[
                    ShChip(
                      label: diet,
                      active: draft.customDietary == diet,
                      onTap: () => store.updateDonationDraft((d) => d.copyWith(customDietary: diet)),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              gap,
              ShTextField(
                label: 'Nama / Jenis Makanan',
                controller: _foodName,
                hint: 'Contoh: Nasi Kotak Ayam Goreng',
                required: true,
                validator: Validators.all([Validators.required(), Validators.minLength(3)]),
              ),
              gap,
              ShTextField(
                label: 'Jumlah Porsi (Orang)',
                controller: _portions,
                required: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: Validators.all([
                  Validators.required(),
                  Validators.minNumber(1),
                  Validators.maxNumber(200),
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
                      readOnly: true,
                      onTap: () => _pickTime(_cook),
                      suffix: const Icon(Icons.schedule_rounded, size: 18, color: AppColors.textMuted),
                      validator: Validators.required(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ShTextField(
                      label: 'Batas Layak',
                      controller: _expiry,
                      required: true,
                      readOnly: true,
                      onTap: () => _pickTime(_expiry),
                      suffix: const Icon(Icons.schedule_rounded, size: 18, color: AppColors.textMuted),
                      validator: Validators.required(),
                    ),
                  ),
                ],
              ),
              gap,
              ShTextField(
                label: 'Alamat Pengambilan / Drop-off',
                controller: _address,
                required: true,
                validator: Validators.all([Validators.required(), Validators.minLength(6)]),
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
            if (!isDirect) ...[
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
              label: 'Lanjut ke Ringkasan${isDirect ? '' : ' (${formatRupiah(total)})'}',
              block: true,
              onPressed: (!isDirect && foods.isEmpty) ? null : () => _submit(isDirect),
            ),
          ],
        ),
      ),
    );
  }
}
