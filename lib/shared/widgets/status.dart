import '../../core/widgets/widgets.dart';
import '../models/models.dart';

/// `State.formatStatus` — label & warna badge status.
(String, BadgeTone) donationStatusInfo(DonationStatus s) => switch (s) {
      DonationStatus.pending => ('Menunggu', BadgeTone.warning),
      DonationStatus.accepted => ('Diterima UMKM', BadgeTone.info),
      DonationStatus.preparing => ('Sedang Disiapkan', BadgeTone.info),
      DonationStatus.ready => ('Siap Diambil', BadgeTone.forest),
      DonationStatus.completed => ('Selesai', BadgeTone.success),
      DonationStatus.cancelled => ('Dibatalkan', BadgeTone.neutral),
    };

(String, BadgeTone) requestStatusInfo(RequestStatus s) => switch (s) {
      RequestStatus.submitted => ('Menunggu Konfirmasi', BadgeTone.warning),
      RequestStatus.approved => ('Disetujui', BadgeTone.info),
      RequestStatus.ready => ('Siap Diambil', BadgeTone.forest),
      RequestStatus.received => ('Sudah Diterima', BadgeTone.success),
      RequestStatus.rejected => ('Ditolak', BadgeTone.error),
    };

StatusBadge donationBadge(DonationStatus s) {
  final (label, tone) = donationStatusInfo(s);
  return StatusBadge(label, tone: tone);
}

StatusBadge requestBadge(RequestStatus s) {
  final (label, tone) = requestStatusInfo(s);
  return StatusBadge(label, tone: tone);
}

List<TimelineEntry> timelineEntries(List<TimelineStep> steps) => [
      for (final t in steps)
        TimelineEntry(
          title: t.label,
          description: t.desc,
          time: t.time,
          state: t.current
              ? TimelineState.current
              : t.done
                  ? TimelineState.done
                  : TimelineState.upcoming,
        ),
    ];
