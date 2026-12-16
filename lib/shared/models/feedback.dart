/// Rating dua arah per transaksi & laporan (report) pengguna.
library;

import 'app_role.dart';

/// Sebutan peran untuk teks UI.
String roleNoun(AppRole r) => switch (r) {
      AppRole.donor => 'Donatur',
      AppRole.umkm => 'Mitra UMKM',
      AppRole.beneficiary => 'Penerima',
      AppRole.admin => 'Admin',
    };

/// Satu pihak lain dalam transaksi yang bisa dinilai / dilaporkan.
class FeedbackParty {
  const FeedbackParty({required this.role, required this.name, this.id = ''});
  final AppRole role;
  final String name;

  /// umkmId untuk UMKM; kosong untuk pihak lain (server yang menautkan akunnya).
  final String id;
}

/// Penilaian satu pihak terhadap pihak lain setelah transaksi selesai.
class TransactionRating {
  const TransactionRating({
    required this.id,
    required this.txId,
    required this.fromRole,
    required this.fromName,
    required this.toRole,
    required this.toName,
    required this.stars,
    this.toId = '',
    this.review = '',
    this.tags = const [],
    this.createdAt = 'Baru saja',
  });

  final String id;

  /// Kode transaksi (`DON-…`, `FID-…`, `REQ-…`).
  final String txId;
  final AppRole fromRole;
  final String fromName;
  final AppRole toRole;
  final String toName;

  /// umkmId bila yang dinilai UMKM.
  final String toId;
  final int stars;
  final String review;
  final List<String> tags;
  final String createdAt;
}

/// Pilihan cepat ulasan sesuai peran yang dinilai.
List<String> ratingTagsFor(AppRole target) => switch (target) {
      AppRole.umkm => const ['Makanan enak', 'Porsi sesuai', 'Tepat waktu', 'Kemasan rapi', 'Ramah'],
      AppRole.donor => const ['Pembayaran lancar', 'Komunikatif', 'Ramah', 'Instruksi jelas'],
      AppRole.beneficiary => const ['Tepat waktu ambil', 'Komunikatif', 'Ramah', 'Sopan'],
      AppRole.admin => const [],
    };

enum ReportStatus {
  submitted,
  reviewing,
  resolved,
  rejected;

  static ReportStatus fromDb(String? s) => switch (s) {
        'ditinjau' => ReportStatus.reviewing,
        'selesai' => ReportStatus.resolved,
        'ditolak' => ReportStatus.rejected,
        _ => ReportStatus.submitted,
      };

  String get db => switch (this) {
        ReportStatus.submitted => 'baru',
        ReportStatus.reviewing => 'ditinjau',
        ReportStatus.resolved => 'selesai',
        ReportStatus.rejected => 'ditolak',
      };

  String get label => switch (this) {
        ReportStatus.submitted => 'Laporan Baru',
        ReportStatus.reviewing => 'Sedang Ditinjau',
        ReportStatus.resolved => 'Selesai Ditindak',
        ReportStatus.rejected => 'Tidak Terbukti',
      };

  bool get isOpen => this == ReportStatus.submitted || this == ReportStatus.reviewing;
}

/// Kategori laporan sesuai peran yang dilaporkan.
List<String> reportCategoriesFor(AppRole target) => switch (target) {
      AppRole.umkm => const [
          'Makanan tidak sesuai pesanan',
          'Makanan basi / tidak layak',
          'Pesanan tidak dikirim',
          'Bukti penyerahan palsu',
          'Perilaku tidak sopan',
          'Lainnya',
        ],
      AppRole.donor => const [
          'Bukti pembayaran palsu',
          'Spam / pesan mengganggu',
          'Perilaku tidak sopan',
          'Penipuan',
          'Lainnya',
        ],
      AppRole.beneficiary => const [
          'Tidak mengambil makanan',
          'Menjual kembali makanan donasi',
          'Data penerima palsu',
          'Perilaku tidak sopan',
          'Lainnya',
        ],
      AppRole.admin => const ['Lainnya'],
    };

/// Laporan pengguna terhadap pihak lain dalam transaksi — ditinjau Admin.
class UserReport {
  const UserReport({
    required this.id,
    required this.txId,
    required this.reporterRole,
    required this.reporterName,
    required this.reportedRole,
    required this.reportedName,
    required this.category,
    required this.description,
    this.reportedId = '',
    this.status = ReportStatus.submitted,
    this.adminNote = '',
    this.createdAt = 'Baru saja',
    this.remoteId = '',
  });

  /// Kode laporan (`LAP-YYYY-NNNNNN`).
  final String id;
  final String txId;
  final AppRole reporterRole;
  final String reporterName;
  final AppRole reportedRole;
  final String reportedName;
  final String reportedId;
  final String category;
  final String description;
  final ReportStatus status;
  final String adminNote;
  final String createdAt;

  /// UUID baris `laporan_pengguna` (akun asli).
  final String remoteId;

  UserReport copyWith({ReportStatus? status, String? adminNote}) => UserReport(
        id: id,
        txId: txId,
        reporterRole: reporterRole,
        reporterName: reporterName,
        reportedRole: reportedRole,
        reportedName: reportedName,
        reportedId: reportedId,
        category: category,
        description: description,
        status: status ?? this.status,
        adminNote: adminNote ?? this.adminNote,
        createdAt: createdAt,
        remoteId: remoteId,
      );
}
