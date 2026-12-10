import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum TimelineState { done, current, upcoming }

class TimelineEntry {
  const TimelineEntry({
    required this.title,
    required this.state,
    this.description,
    this.time,
    this.action,
  });

  final String title;
  final String? description;
  final String? time;
  final TimelineState state;

  /// Widget opsional di bawah deskripsi (mis. tautan "Lihat Bukti Pengiriman").
  final Widget? action;
}

/// `.timeline` — titik selesai (forest), sekarang (oranye berdenyut), mendatang (abu).
class ShTimeline extends StatelessWidget {
  const ShTimeline({super.key, required this.entries});
  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++)
          _TimelineItem(entry: entries[i], isLast: i == entries.length - 1),
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({required this.entry, required this.isLast});

  final TimelineEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final done = entry.state == TimelineState.done;
    final current = entry.state == TimelineState.current;
    final dotColor = done
        ? AppColors.forest700
        : current
            ? AppColors.orange500
            : AppColors.brown100;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                current ? _PulsingDot(color: dotColor) : _Dot(color: dotColor, done: done),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: 4),
                      color: done ? AppColors.forest700 : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          entry.title,
                          style: AppText.bodySm.w700.copyWith(
                            color: entry.state == TimelineState.upcoming
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (entry.time != null && entry.time != '-')
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(entry.time!, style: AppText.micro.muted.num),
                        ),
                    ],
                  ),
                  if (entry.description != null) ...[
                    const SizedBox(height: 2),
                    Text(entry.description!, style: AppText.caption),
                  ],
                  ?entry.action,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.done});
  final Color color;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: done ? AppColors.forest700 : AppColors.borderStrong, width: 2),
      ),
      child: done ? const Icon(Icons.check_rounded, size: 13, color: AppColors.white) : null,
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.color});
  final Color color;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0x47E9A85B),
              spreadRadius: 2 + 3 * _c.value,
            ),
          ],
        ),
        child: const Icon(Icons.more_horiz_rounded, size: 13, color: AppColors.white),
      ),
    );
  }
}
