import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';

/// ADMIN-04 — Pemasaran Digital (Kelola Voucher Promo, SEO & Kampanye Media Sosial).
class AdminMarketingPage extends ConsumerWidget {
  const AdminMarketingPage({super.key});

  void _openVoucherForm(BuildContext context, [Voucher? editing]) {
    showShSheet<void>(
      context,
      title: editing == null ? 'Buat Voucher Baru' : 'Edit Voucher ${editing.code}',
      builder: (ctx) => _VoucherForm(editing: editing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final vouchers = data.vouchers;
    final sharesCount = data.localEventCounts['share'] ?? 0;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Pemasaran Digital & Promo',
        back: false,
        dark: true,
        actions: [
          ShButton(
            label: '+ Voucher',
            variant: ShButtonVariant.accent,
            small: true,
            onPressed: () => _openVoucherForm(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            soft: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Status SEO & Media Sosial', style: AppText.cardTitle),
                const SizedBox(height: 8),
                KvRow(label: 'Meta SEO & Open Graph', value: 'Aktif (web/index.html)', valueStyle: AppText.bodySm.w700.success),
                KvRow(label: 'Sitemap & Robots.txt', value: 'Terpasang', valueStyle: AppText.bodySm.w700.success),
                KvRow(label: 'Total Aktivitas Share', value: '$sharesCount kali dibagikan', last: true),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Daftar Kode Voucher (${vouchers.length})', style: AppText.section),
          const SizedBox(height: 10),
          if (vouchers.isEmpty)
            StateBox(
              icon: Icons.local_offer_outlined,
              title: 'Belum Ada Voucher',
              message: 'Buat kode promo pertama untuk meningkatkan konversi donasi.',
              actionLabel: 'Buat Voucher',
              onAction: () => _openVoucherForm(context),
            )
          else
            for (final v in vouchers) ...[
              ShCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusBadge(v.code, tone: BadgeTone.orange),
                        const SizedBox(width: 8),
                        StatusBadge(
                          v.active ? 'Aktif' : 'Nonaktif',
                          tone: v.active ? BadgeTone.success : BadgeTone.neutral,
                        ),
                        const Spacer(),
                        ShToggle(
                          value: v.active,
                          onChanged: (_) => store.adminUpsertVoucher(v.copyWith(active: !v.active)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(v.title, style: AppText.bodySm.w700),
                    Text(v.description, style: AppText.caption),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Min. ${formatRupiah(v.minOrder)} · Terpakai ${v.usedCount}/${v.quota}',
                            style: AppText.micro.muted,
                          ),
                        ),
                        ShIconButton(
                          icon: Icons.edit_outlined,
                          style: ShIconButtonStyle.soft,
                          iconSize: 18,
                          onTap: () => _openVoucherForm(context, v),
                        ),
                        const SizedBox(width: 6),
                        ShIconButton(
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.error,
                          style: ShIconButtonStyle.soft,
                          iconSize: 18,
                          onTap: () {
                            store.adminDeleteVoucher(v.id);
                            showShToast(context, 'Voucher ${v.code} dihapus.');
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

class _VoucherForm extends ConsumerStatefulWidget {
  const _VoucherForm({this.editing});
  final Voucher? editing;

  @override
  ConsumerState<_VoucherForm> createState() => _VoucherFormState();
}

class _VoucherFormState extends ConsumerState<_VoucherForm> {
  final _formKey = GlobalKey<FormState>();
  late String _type = widget.editing?.discountType ?? 'percent';
  late final TextEditingController _code = TextEditingController(text: widget.editing?.code ?? '');
  late final TextEditingController _title = TextEditingController(text: widget.editing?.title ?? '');
  late final TextEditingController _desc = TextEditingController(text: widget.editing?.description ?? '');
  late final TextEditingController _val = TextEditingController(text: '${widget.editing?.value ?? 10}');
  late final TextEditingController _max = TextEditingController(text: '${widget.editing?.maxDiscount ?? 20000}');
  late final TextEditingController _min = TextEditingController(text: '${widget.editing?.minOrder ?? 25000}');
  late final TextEditingController _quota = TextEditingController(text: '${widget.editing?.quota ?? 100}');

  @override
  void dispose() {
    for (final c in [_code, _title, _desc, _val, _max, _min, _quota]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = ref.read(appStoreProvider.notifier);
    final v = Voucher(
      id: widget.editing?.id ?? 'new',
      code: _code.text.trim().toUpperCase(),
      title: _title.text.trim(),
      description: _desc.text.trim(),
      discountType: _type,
      value: int.tryParse(_val.text) ?? 10,
      maxDiscount: int.tryParse(_max.text) ?? 0,
      minOrder: int.tryParse(_min.text) ?? 0,
      quota: int.tryParse(_quota.text) ?? 100,
      usedCount: widget.editing?.usedCount ?? 0,
      active: widget.editing?.active ?? true,
    );
    store.adminUpsertVoucher(v, isNew: widget.editing == null);
    Navigator.of(context).pop();
    showShToast(context, 'Voucher ${v.code} disimpan!', ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShTextField(label: 'Kode Voucher', controller: _code, required: true, validator: Validators.required()),
          const SizedBox(height: 10),
          ShTextField(label: 'Judul Promo', controller: _title, required: true, validator: Validators.required()),
          const SizedBox(height: 10),
          ShDropdown<String>(
            label: 'Tipe Diskon',
            value: _type,
            items: const ['percent', 'fixed', 'free_shipping'],
            itemLabel: (t) => switch (t) {
              'percent' => 'Persentase (%)',
              'free_shipping' => 'Subsidi Ongkir (Rp)',
              _ => 'Nominal Tetap (Rp)',
            },
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ShTextField(
                  label: _type == 'percent' ? 'Nilai (%)' : 'Nilai (Rp)',
                  controller: _val,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ShTextField(
                  label: 'Maks. Diskon (Rp)',
                  controller: _max,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ShTextField(
                  label: 'Min. Belanja (Rp)',
                  controller: _min,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ShTextField(
                  label: 'Kuota Pemakaian',
                  controller: _quota,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ShTextField(label: 'Deskripsi Singkat', controller: _desc, maxLines: 2, minLines: 2),
          const SizedBox(height: 16),
          ShButton(label: 'Simpan Voucher', block: true, onPressed: _save),
        ],
      ),
    );
  }
}
