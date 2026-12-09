import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../features/auth/state/auth_controller.dart';
import '../state/app_store.dart';

const returnReasons = [
  'Kualitas Makanan Tidak Layak',
  'Jumlah Porsi Tidak Sesuai',
  'Keterlambatan Pengiriman Kurir',
  'Kendala Pembayaran / Duplikat',
  'Lainnya',
];

const returnSolutions = [
  'Penggantian Paket',
  'Kredit Donasi',
  'Pengembalian Dana',
];

/// Modal pengajuan retur / komplain pesanan untuk Keamanan & Perlindungan Konsumen.
Future<void> showReturnRequestSheet(BuildContext context, {required String orderCode}) {
  return showShSheet<void>(
    context,
    title: 'Ajukan Retur / Komplain',
    builder: (ctx) => _ReturnRequestForm(orderCode: orderCode),
  );
}

class _ReturnRequestForm extends ConsumerStatefulWidget {
  const _ReturnRequestForm({required this.orderCode});
  final String orderCode;

  @override
  ConsumerState<_ReturnRequestForm> createState() => _ReturnRequestFormState();
}

class _ReturnRequestFormState extends ConsumerState<_ReturnRequestForm> {
  final _formKey = GlobalKey<FormState>();
  final _detail = TextEditingController();
  String _reason = returnReasons.first;
  String _solution = returnSolutions.first;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final role = ref.read(authControllerProvider).role;
    final req = ref.read(appStoreProvider.notifier).submitReturnRequest(
          orderCode: widget.orderCode,
          reason: _reason,
          detail: _detail.text,
          requestedSolution: _solution,
          authorRole: role,
        );
    Navigator.of(context).pop();
    showShToast(context, 'Pengajuan ${req.code} diterima & sedang ditinjau Admin.', ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShCard(
            soft: true,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.forest700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Transaksi: ${widget.orderCode} · Dilindungi Garansi Retur Shareasa',
                    style: AppText.caption.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ShDropdown<String>(
            label: 'Alasan Pengajuan',
            value: _reason,
            items: returnReasons,
            onChanged: (v) => setState(() => _reason = v),
          ),
          const SizedBox(height: 12),
          ShDropdown<String>(
            label: 'Solusi yang Diharapkan',
            value: _solution,
            items: returnSolutions,
            onChanged: (v) => setState(() => _solution = v),
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Kronologi / Detail Kendala',
            controller: _detail,
            hint: 'Jelaskan kendala yang terjadi agar tim Admin dapat segera memproses...',
            required: true,
            maxLines: 3,
            minLines: 3,
            validator: Validators.all([Validators.required(), Validators.minLength(10)]),
          ),
          const SizedBox(height: 16),
          ShButton(
            label: 'Kirim Pengajuan Retur',
            block: true,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
