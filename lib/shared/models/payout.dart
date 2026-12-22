/// Dompet & pencairan dana harian vendor UMKM.
library;

enum PayoutBatchStatus {
  /// Saldo sudah masuk dompet vendor, menunggu Admin mentransfer ke rekening vendor.
  pendingTransfer,

  /// Admin sudah mentransfer ke rekening / e-wallet vendor.
  transferred;

  static PayoutBatchStatus fromDb(String? s) =>
      s == 'sudah_transfer' ? PayoutBatchStatus.transferred : PayoutBatchStatus.pendingTransfer;

  String get db => this == PayoutBatchStatus.transferred ? 'sudah_transfer' : 'perlu_transfer';

  String get label => this == PayoutBatchStatus.transferred ? 'Sudah Ditransfer' : 'Perlu Ditransfer';
}

/// Satu pencairan harian untuk satu vendor (gabungan beberapa pesanan).
class PayoutBatch {
  const PayoutBatch({
    required this.id,
    required this.umkmId,
    required this.umkmName,
    required this.date,
    required this.amount,
    required this.orderIds,
    this.commissionTotal = 0,
    this.platformTotal = 0,
    this.adminTaxTotal = 0,
    this.foodTaxTotal = 0,
    this.status = PayoutBatchStatus.pendingTransfer,
    this.transferredAt = '',
    this.note = '',
    this.bankName = '',
    this.accountNumber = '',
    this.accountHolder = '',
    this.balanceAlreadyDeducted = false,
  });

  final String id;
  final String umkmId;
  final String umkmName;

  /// Tanggal pencairan (yyyy-MM-dd).
  final String date;

  /// Total yang menjadi hak vendor.
  final int amount;
  final List<String> orderIds;

  /// Total komisi Shareasa dari pesanan dalam batch ini.
  final int commissionTotal;

  /// Total pendapatan bersih Shareasa dari pesanan dalam batch ini.
  final int platformTotal;

  /// PPN biaya admin yang ditahan Shareasa untuk disetor.
  final int adminTaxTotal;

  /// Pajak restoran yang ikut ditransfer ke vendor (vendor yang menyetor).
  final int foodTaxTotal;
  final PayoutBatchStatus status;
  final String transferredAt;
  final String note;
  final String bankName;
  final String accountNumber;
  final String accountHolder;
  final bool balanceAlreadyDeducted;

  int get orderCount => orderIds.length;
  bool get isTransferred => status == PayoutBatchStatus.transferred;
  String get bankLabel => bankName.trim().isNotEmpty && accountNumber.trim().isNotEmpty
      ? '$bankName · $accountNumber${accountHolder.trim().isNotEmpty ? ' · a.n. $accountHolder' : ''}'
      : '';

  PayoutBatch copyWith({
    PayoutBatchStatus? status,
    String? transferredAt,
    String? note,
    String? bankName,
    String? accountNumber,
    String? accountHolder,
    bool? balanceAlreadyDeducted,
  }) =>
      PayoutBatch(
        id: id,
        umkmId: umkmId,
        umkmName: umkmName,
        date: date,
        amount: amount,
        orderIds: orderIds,
        commissionTotal: commissionTotal,
        platformTotal: platformTotal,
        adminTaxTotal: adminTaxTotal,
        foodTaxTotal: foodTaxTotal,
        status: status ?? this.status,
        transferredAt: transferredAt ?? this.transferredAt,
        note: note ?? this.note,
        bankName: bankName ?? this.bankName,
        accountNumber: accountNumber ?? this.accountNumber,
        accountHolder: accountHolder ?? this.accountHolder,
        balanceAlreadyDeducted: balanceAlreadyDeducted ?? this.balanceAlreadyDeducted,
      );
}

/// Rekening tujuan transfer milik vendor.
class VendorBankAccount {
  const VendorBankAccount({this.bankName = '', this.accountNumber = '', this.accountHolder = ''});

  /// Nama bank / e-wallet (mis. BCA, BRI, DANA, GoPay).
  final String bankName;
  final String accountNumber;
  final String accountHolder;

  bool get isComplete => bankName.trim().isNotEmpty && accountNumber.trim().isNotEmpty && accountHolder.trim().isNotEmpty;

  String get label => isComplete ? '$bankName · $accountNumber · a.n. $accountHolder' : 'Belum diisi';

  /// MODE UJI: rekening bohongan yang sama untuk semua UMKM (bukan rekening sungguhan).
  static VendorBankAccount testAccount(String storeName) => VendorBankAccount(
        bankName: 'Bank Percobaan',
        accountNumber: '0000-1234-5678',
        accountHolder: storeName.trim().isEmpty ? 'UMKM Percobaan' : storeName.trim(),
      );
}
