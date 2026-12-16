import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/social_share_sheet.dart';
import '../../auth/state/auth_controller.dart';

/// DON-03 — Detail Paket Donasi (Galeri Multi-Foto, Video Dapur, Spesifikasi, Wishlist, Keranjang, Ulasan).
class DonorFoodDetailPage extends ConsumerStatefulWidget {
  const DonorFoodDetailPage({super.key, required this.foodId});
  final String foodId;

  @override
  ConsumerState<DonorFoodDetailPage> createState() => _DonorFoodDetailPageState();
}

class _DonorFoodDetailPageState extends ConsumerState<DonorFoodDetailPage> {
  int _photoIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(appStoreProvider.notifier).trackEvent(
            'product_view',
            pagePath: '/donor/food/${widget.foodId}',
            productId: widget.foodId,
          );
    });
  }

  void _openVideoModal(BuildContext context, FoodProduct food) {
    showShModal<void>(
      context,
      title: 'Video Dapur & Penyajian',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 170,
            decoration: BoxDecoration(
              color: AppColors.forest900,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(opacity: 0.45, child: FoodImage(food.image)),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(color: AppColors.orange500, shape: BoxShape.circle),
                        child: const Icon(Icons.play_arrow_rounded, size: 34, color: AppColors.brown900),
                      ),
                      const SizedBox(height: 8),
                      Text('Pratinjau Video Higienitas & Kemasan', style: AppText.caption.w700.white),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Lihat proses masak segar, pengemasan food-grade, dan standar kebersihan mitra untuk ${food.name}.',
            style: AppText.bodySm.secondary,
          ),
        ],
      ),
      actionsBuilder: (ctx) => [
        Expanded(
          child: ShButton(
            label: 'Tutup',
            variant: ShButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ShButton(
            label: 'Putar Video',
            icon: Icons.open_in_new_rounded,
            onPressed: () async {
              Navigator.of(ctx).pop();
              final url = Uri.parse(
                food.videoUrl.isNotEmpty ? food.videoUrl : 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
              );
              try {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              } catch (_) {}
            },
          ),
        ),
      ],
    );
  }

  void _openReviewSheet(BuildContext context, FoodProduct food) {
    showShSheet<void>(
      context,
      title: 'Tulis Ulasan Produk',
      builder: (ctx) => _ReviewForm(food: food),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final food = data.foodById(widget.foodId);
    final connected = data.foodAcceptsOrders(widget.foodId);
    if (food == null) {
      return const NotFoundScaffold(
        title: 'Detail Makanan',
        heading: 'Makanan Tidak Ditemukan',
        message: 'Paket makanan tidak tersedia.',
        actionLabel: 'Kembali',
        actionRoute: '/donor/discover',
      );
    }
    final umkm = data.umkmById(food.umkmId);
    final currency = data.settings.currency;
    final photos = food.allPhotos;
    final isWishlisted = data.isWishlisted(food.id);
    final reviews = data.reviewsForProduct(food.id);
    final avgRating = reviews.isEmpty
        ? food.rating
        : reviews.fold<int>(0, (s, r) => s + r.rating) / reviews.length;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Detail Paket Donasi',
        actions: [
          ShIconButton(
            icon: isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: isWishlisted ? const Color(0xFFE11D48) : AppColors.textPrimary,
            style: ShIconButtonStyle.soft,
            iconSize: 19,
            tooltip: isWishlisted ? 'Hapus dari Wishlist' : 'Simpan ke Wishlist',
            onTap: () {
              store.toggleWishlist(food.id);
              showShToast(
                context,
                isWishlisted ? 'Dihapus dari Wishlist.' : 'Disimpan ke Wishlist!',
                ToastType.success,
              );
            },
          ),
          const SizedBox(width: 6),
          ShIconButton(
            icon: Icons.share_outlined,
            style: ShIconButtonStyle.soft,
            iconSize: 19,
            tooltip: 'Bagikan Produk',
            onTap: () => showSocialShareSheet(
              context,
              ref,
              title: food.name,
              description:
                  'Bantu donasikan ${food.name} (${formatCurrency(food.pricePerPortion, currency)}/porsi) lewat ${umkm?.name ?? 'UMKM Shareasa'}!',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          SizedBox(
            height: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  itemCount: photos.length,
                  onPageChanged: (i) => setState(() => _photoIndex = i),
                  itemBuilder: (_, i) => FoodImage(photos[i], background: AppColors.cream100),
                ),
                Positioned(
                  left: 16,
                  bottom: 12,
                  child: Row(
                    children: [
                      StatusBadge(food.category, tone: BadgeTone.white),
                      const SizedBox(width: 6),
                      StatusBadge(food.dietary, tone: BadgeTone.success),
                    ],
                  ),
                ),
                if (photos.length > 1)
                  Positioned(
                    right: 16,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xB8000000),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${_photoIndex + 1}/${photos.length} Foto',
                        style: AppText.micro.white,
                      ),
                    ),
                  ),
                Positioned(
                  right: 14,
                  top: 12,
                  child: Material(
                    color: const Color(0xD9163B2C),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: InkWell(
                      onTap: () => _openVideoModal(context, food),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_circle_outline_rounded, size: 16, color: AppColors.orange500),
                            const SizedBox(width: 5),
                            Text('Video Dapur', style: AppText.micro.w700.white),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(food.name, style: AppText.title)),
                    const SizedBox(width: 8),
                    StatusBadge('★ ${avgRating.toStringAsFixed(1)} (${reviews.length})', tone: BadgeTone.orange),
                  ],
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    text: formatCurrency(food.pricePerPortion, currency),
                    style: AppText.section.forest.num,
                    children: [
                      TextSpan(text: ' / porsi', style: AppText.caption),
                      if (currency != 'IDR')
                        TextSpan(text: ' (${formatRupiah(food.pricePerPortion)})', style: AppText.micro.muted),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ShCard(
                  soft: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Progres Target Harian', style: AppText.caption.w700.withColor(AppColors.textPrimary))),
                          Text(
                            '${food.fundedPortions} / ${food.targetPortions} Porsi (${food.fundingPercent}%)',
                            style: AppText.caption.w800.forest.num,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ShProgressBar(value: food.fundingProgress),
                      const SizedBox(height: 8),
                      Text('Stok siap salur real-time: ${food.stockAvailable} porsi.', style: AppText.micro.muted),
                    ],
                  ),
                ),
                if (umkm != null) ...[
                  const SizedBox(height: 16),
                  ShCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => context.push('/donor/umkm/${umkm.id}'),
                    child: Row(
                      children: [
                        FoodImage(umkm.image, width: 46, height: 46, radius: AppRadius.md),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(child: Text(umkm.name, style: AppText.cardTitle, overflow: TextOverflow.ellipsis)),
                                  const SizedBox(width: 8),
                                  StatusBadge(umkm.verified ? 'Terverifikasi' : 'Mitra'),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text([umkm.area, ?formatDistanceOrNull(umkm.distanceKm), '★ ${umkm.rating}'].join(' · '), style: AppText.caption),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Deskripsi, Kelayakan & Spesifikasi', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      Text(food.description, style: AppText.bodySm.secondary),
                      const Divider(height: 24),
                      KvRow(label: 'Waktu Masak', value: food.cookingTime),
                      KvRow(label: 'Layak Konsumsi Hingga', value: food.expiryTime),
                      KvRow(label: 'Jadwal Penyaluran', value: food.pickupWindow),
                      KvRow(label: 'Estimasi Ongkir Lokal', value: 'Mulai Rp 0 (Relawan)', last: food.specs.isEmpty),
                      for (final e in food.specs.entries)
                        KvRow(
                          label: e.key,
                          value: e.value,
                          last: e.key == food.specs.keys.last,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Ulasan & Rating (${reviews.length})', style: AppText.cardTitle)),
                          ShButton(
                            label: 'Tulis Ulasan',
                            icon: Icons.rate_review_outlined,
                            variant: ShButtonVariant.secondary,
                            small: true,
                            onPressed: () => _openReviewSheet(context, food),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (reviews.isEmpty)
                        Text(
                          'Belum ada ulasan untuk menu ini. Jadilah donatur pertama yang memberi ulasan!',
                          style: AppText.caption,
                        )
                      else
                        for (final rev in reviews) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: AppColors.cream50,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(rev.authorName, style: AppText.bodySm.w700)),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var s = 1; s <= 5; s++)
                                          Icon(
                                            s <= rev.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                                            size: 14,
                                            color: AppColors.orange500,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(rev.comment, style: AppText.caption.withColor(AppColors.textPrimary)),
                                const SizedBox(height: 4),
                                Text('${rev.verified ? 'Terverifikasi · ' : ''}${rev.createdAt}', style: AppText.micro.muted),
                              ],
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mulai dari', style: AppText.caption),
                  Text('${formatCurrency(food.pricePerPortion, currency)}/porsi', style: AppText.cardTitle.forest.num),
                  if (!connected)
                    Text('Warung belum terhubung · belum bisa dipesan', style: AppText.micro.muted),
                ],
              ),
            ),
            ShButton(
              label: '+ Keranjang',
              variant: ShButtonVariant.secondary,
              small: true,
              onPressed: food.isAvailable && connected
                  ? () {
                      if (!store.addToCart(food.id, portions: 2)) {
                        showShToast(context, AppData.notConnectedMessage, ToastType.warning);
                        return;
                      }
                      showShToast(context, '2 porsi ditambahkan ke keranjang.', ToastType.success);
                    }
                  : null,
            ),
            const SizedBox(width: 8),
            ShButton(
              // Label ringkas agar harga + 2 tombol muat di layar HP (sebelumnya meluber).
              label: 'Donasikan',
              small: true,
              onPressed: food.isAvailable && connected
                  ? () {
                      store.startSponsorDraft(food.id);
                      context.push('/donor/donate/new');
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  const _ReviewForm({required this.food});
  final FoodProduct food;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  int _stars = 5;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Beri penilaian untuk ${widget.food.name}', style: AppText.caption),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var s = 1; s <= 5; s++)
              IconButton(
                onPressed: () => setState(() => _stars = s),
                icon: Icon(
                  s <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 32,
                  color: AppColors.orange500,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ShTextField(
          label: 'Ulasan Anda',
          controller: _comment,
          hint: 'Ceritakan kualitas makanan, kemasan, atau ketepatan waktu penyaluran...',
          maxLines: 3,
          minLines: 3,
        ),
        const SizedBox(height: 16),
        ShButton(
          label: 'Kirim Ulasan',
          block: true,
          onPressed: () {
            if (_comment.text.trim().length < 5) {
              showShToast(context, 'Tulis ulasan minimal 5 karakter.', ToastType.warning);
              return;
            }
            final role = ref.read(authControllerProvider).role;
            ref.read(appStoreProvider.notifier).addReview(
                  productId: widget.food.id,
                  umkmId: widget.food.umkmId,
                  rating: _stars,
                  comment: _comment.text,
                  authorRole: role,
                );
            Navigator.of(context).pop();
            showShToast(context, 'Terima kasih! Ulasan Anda berhasil ditambahkan.', ToastType.success);
          },
        ),
      ],
    );
  }
}
