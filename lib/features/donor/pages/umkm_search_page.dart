import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';

/// Donatur — Cari Warung UMKM: cari berdasarkan nama warung, area, alamat, atau kategori.
/// Warung yang terhubung ke akun UMKM (bisa menerima pesanan) tampil lebih dulu, lalu yang terdekat.
class UmkmSearchPage extends ConsumerStatefulWidget {
  const UmkmSearchPage({super.key});

  @override
  ConsumerState<UmkmSearchPage> createState() => _UmkmSearchPageState();
}

class _UmkmSearchPageState extends ConsumerState<UmkmSearchPage> {
  final _search = TextEditingController();
  String _query = '';
  bool _onlyOrderable = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Umkm> _results(AppData data) {
    final q = _query.trim().toLowerCase();
    final list = data.umkms.where((u) {
      if (_onlyOrderable && !data.acceptsOrders(u)) return false;
      if (q.isEmpty) return true;
      return [u.name, u.area, u.address, u.category, u.owner].any((f) => f.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) {
        final byOrder = (data.acceptsOrders(b) ? 1 : 0).compareTo(data.acceptsOrders(a) ? 1 : 0);
        if (byOrder != 0) return byOrder;
        return (a.distanceKm ?? 9999).compareTo(b.distanceKm ?? 9999);
      });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final results = _results(data);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Cari Warung UMKM'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSearchBar(
            key: const ValueKey('umkm-search'),
            controller: _search,
            hint: 'Cari nama warung, area, atau kategori...',
            onChanged: (v) => setState(() => _query = v),
            onClear: () {
              _search.clear();
              setState(() => _query = '');
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text('${results.length} warung ditemukan', style: AppText.caption)),
              Text('Bisa dipesan saja', style: AppText.caption),
              Switch(
                value: _onlyOrderable,
                onChanged: (v) => setState(() => _onlyOrderable = v),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (results.isEmpty)
            StateBox(
              icon: Icons.storefront_outlined,
              title: 'Warung Tidak Ditemukan',
              message: _query.trim().isEmpty
                  ? 'Belum ada warung yang bisa ditampilkan.'
                  : 'Tidak ada warung yang cocok dengan "${_query.trim()}".',
            )
          else
            for (final u in results) ...[
              UmkmListCard(
                umkm: u,
                foods: data.products.where((p) => p.umkmId == u.id).toList(),
                onTap: () => context.push('/donor/umkm/${u.id}'),
              ),
              if (!data.acceptsOrders(u))
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text('Belum terhubung ke akun UMKM · belum bisa dipesan', style: AppText.micro.muted),
                ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}
