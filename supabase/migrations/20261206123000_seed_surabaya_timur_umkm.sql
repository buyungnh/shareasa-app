-- Seed 13 UMKM nyata Surabaya Timur (sekitar ITS & UNAIR) yang memiliki harga acuan
-- beserta 3 menu per vendor (39 produk) & koordinat Google Maps asli.
-- Idempotent: aman dijalankan ulang berkat ON CONFLICT (id) DO UPDATE.

INSERT INTO public.umkm (
  id, nama_umkm, deskripsi, kategori, alamat, no_hp, pemilik, area,
  jam_buka, halal, terverifikasi, rating, total_tersalurkan, lat, lng, foto_url
) VALUES
  (
    '10000000-0000-4000-8000-000000000001',
    'Warung KANE',
    'Warung makan ramai dan terjangkau di sekitar kampus ITS Keputih. Paket donasi disarankan: Nasi + ayam katsu + tempe tahu (sekitar Rp8-12 rb sudah termasuk es teh, 524 ulasan Google). Place ID: ChIJyRSSF6771y0RWg5ZLgK40Ds.',
    'Warung Makan',
    'Jl. KH. Ahmad Dahlan, Keputih Perintis IV No.16A, Keputih, Sukolilo, Surabaya',
    '+62 851-0513-9242',
    '',
    'Keputih, Sukolilo, Surabaya',
    'Sen-Sab 08.00-20.00, Minggu tutup',
    true, false, 4.8, 0, -7.2886082, 112.8014116, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000002',
    'Warung Emak Keputih',
    'Warung nasi rumahan di Keputih dekat ITS. Paket donasi disarankan: Nasi + ayam tepung + sayur (sekitar Rp15 rb, sayur & ikan relatif terjangkau, 40 ulasan Google). Place ID: ChIJd_HJr8v71y0RAZ20c0b3MFU.',
    'Warung Nasi',
    'Jl. KH. Ahmad Dahlan No.48, Keputih, Sukolilo, Surabaya',
    '+62 856-5542-8907',
    '',
    'Keputih, Sukolilo, Surabaya',
    'Setiap hari 07.00-15.00',
    true, false, 4.7, 0, -7.2890043, 112.8002679, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000003',
    'Warung Mbak Fanie''s',
    'Warung makan rumahan di Keputih Timur dengan pilihan lauk dan sayur. Paket donasi disarankan: Nasi + lauk + sayur + minum (sekitar Rp10 rb, 42 ulasan Google). Place ID: ChIJJ0j9cKT71y0R7dqjAA3JZtE.',
    'Warung Makan',
    'Jl. Keputih Timur No.4a, Keputih, Sukolilo, Surabaya',
    '+62 857-3162-5957',
    'Mbak Fanie',
    'Keputih, Sukolilo, Surabaya',
    'Setiap hari 06.00-22.00',
    true, false, 4.6, 0, -7.2916242, 112.7996182, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000004',
    'Warung Bu Mar (Ibuk Marsiati)',
    'Warung prasmanan populer di Gebang Putih Sukolilo dengan lauk pilihan harian. Paket donasi disarankan: Nasi + lauk pilihan + es teh jumbo (sekitar Rp6-10 rb, 474 ulasan Google). Place ID: ChIJXTJMIkD61y0RKQYTaXWLeUA.',
    'Warung Prasmanan',
    'Jl. Asempayung Gg. Regency No.9, Gebang Putih, Sukolilo, Surabaya',
    '+62 31 5930997',
    'Ibu Marsiati',
    'Gebang Putih, Sukolilo, Surabaya',
    'Setiap hari 06.00-22.00',
    true, false, 4.8, 0, -7.2861537, 112.7861373, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000005',
    'Warung Nasi Campur Pak Rohim',
    'Warung nasi campur di Mulyorejo dengan menu andalan krengsengan dan gule. Paket donasi disarankan: Nasi + krengsengan + lodeh (sekitar Rp15 rb, 46 ulasan Google). Place ID: ChIJTeLZDjv71y0Rw5-zQlqf2DE.',
    'Nasi Campur',
    'Jl. Kejawan Putih Tambak No.131, Mulyorejo, Surabaya',
    '+62 813-3470-9236',
    'Pak Rohim',
    'Mulyorejo, Surabaya',
    'Setiap hari 06.00-20.00',
    true, false, 4.3, 0, -7.2745025, 112.8007142, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000006',
    'Mie Ayam Nusantara',
    'Warung mie ayam sangat populer dan ekonomis di Gebang Lor dekat ITS. Paket donasi disarankan: Mie ayam + ceker atau telur puyuh (sekitar Rp7 rb, 886 ulasan Google). Place ID: ChIJJ5bs6hX61y0R6CgNL_FHuYA.',
    'Mie Ayam',
    'Jl. Gebang Lor No.71, Gebang Putih, Sukolilo, Surabaya',
    '+62 857-0497-8847',
    '',
    'Gebang Putih, Sukolilo, Surabaya',
    'Setiap hari 11.00-23.00',
    true, false, 4.7, 0, -7.2808189, 112.7881131, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000007',
    'Pangsit Mie Ayam Jakarta Bu Tin',
    'Warung mie ayam Jakarta dan mie ayam jamur bersih di Gebang Lor. Paket donasi disarankan: Mie ayam + es jeruk (sekitar Rp15 rb/porsi, 144 ulasan Google). Place ID: ChIJGXjDiBX61y0Rq558gRj1h4I.',
    'Mie Ayam',
    'Jl. Gebang Lor No.36, Gebang Putih, Sukolilo, Surabaya',
    '+62 857-3111-5991',
    'Bu Tin',
    'Gebang Putih, Sukolilo, Surabaya',
    'Setiap hari 11.00-21.00',
    true, false, 4.6, 0, -7.281648, 112.787109, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000008',
    'Bakso & Mie Ayam Restu',
    'Warung bakso dan mie ayam di Kejawan Gebang dekat ITS. Paket donasi disarankan: Mie ayam ceker atau bakso (sekitar Rp12 rb, 35 ulasan Google). Place ID: ChIJjVz-wsX71y0RQCvNUikEtuw.',
    'Bakso & Mie Ayam',
    'Jl. Kejawan Gebang No.23, Gebang Putih, Sukolilo, Surabaya',
    '',
    '',
    'Gebang Putih, Sukolilo, Surabaya',
    'Setiap hari 12.00-22.00',
    true, false, 4.5, 0, -7.2852908, 112.8015256, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000009',
    'Nasi Uduk Mbak Utami Khas Cianjur',
    'Warung sarapan nasi uduk khas Cianjur di Mulyosari Kalisari dekat UNAIR Kampus C. Paket donasi disarankan: Nasi uduk komplit + ayam goreng (sekitar Rp12 rb, 14 ulasan Google). Place ID: ChIJn4xaBh361y0RJF8cP_mU2bs.',
    'Sarapan',
    'Jl. Raya Mulyosari No.87-89, Kalisari, Mulyorejo, Surabaya',
    '+62 858-5466-9333',
    '',
    'Kalisari, Mulyorejo, Surabaya',
    'Setiap hari 06.30-11.00',
    true, false, 4.6, 0, -7.2686221, 112.7962436, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000010',
    'Nasi Uduk Bu Yani',
    'Booth sarapan nasi uduk dan bubur ayam di Griya Kalisari Mulyorejo. Paket donasi disarankan: Nasi uduk ayam + minum (sekitar Rp16 rb, bubur ayam Rp13 rb, 5 ulasan Google). Place ID: ChIJqXVBNFr71y0R9Rt76TAOnFE.',
    'Sarapan',
    'Jl. Griya Kalisari No.1A Blok G12, Kalisari, Mulyorejo, Surabaya',
    '+62 813-3040-9545',
    'Bu Yani',
    'Kalisari, Mulyorejo, Surabaya',
    'Setiap hari 06.30-14.00',
    true, false, 4.8, 0, -7.2704515, 112.8042902, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000011',
    'Warung Pecel Ponorogo Pak Amin',
    'Warung kecil pecel Ponorogo dan rawon di Mulyorejo (dekat UNAIR Kampus C), mendukung pembayaran digital. Paket donasi disarankan: Nasi pecel + telur (sekitar Rp17.500, 80 ulasan Google). Place ID: ChIJzyl_9Sb61y0R6MPxZjZHwOc.',
    'Pecel & Rawon',
    'PQJH+F3H, Mulyorejo, Surabaya',
    '+62 857-3317-7668',
    'Pak Amin',
    'Mulyorejo, Surabaya',
    'Sen-Sab 07.00-17.00, Minggu tutup',
    true, false, 4.5, 0, -7.2688049, 112.7777231, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000012',
    'Masakan Padang Cahaya Minang',
    'Warung nasi Padang di Jl. Arief Rahman Hakim Keputih dekat ITS. Paket donasi disarankan: Nasi padang + ayam goreng + es teh jumbo (sekitar Rp18 rb, 62 ulasan Google). Place ID: ChIJNdiTGm761y0RFnv8-csbZ90.',
    'Nasi Padang',
    'Jl. Arief Rahman Hakim No.35, Keputih, Sukolilo, Surabaya',
    '+62 812-3112-4355',
    '',
    'Keputih, Sukolilo, Surabaya',
    'Setiap hari 09.00-21.00',
    true, false, 4.4, 0, -7.2896891, 112.7979947, NULL
  ),
  (
    '10000000-0000-4000-8000-000000000013',
    'WAPO Prasmanan',
    'Warung prasmanan di Jl. Raya Sutorejo Mulyorejo dekat UNAIR Kampus C. Paket donasi disarankan: Nasi + ayam + 1 sayur (sekitar Rp13-17 rb, 801 ulasan Google). Place ID: ChIJ3zPk5vT51y0RkPABATbSFOU.',
    'Warung Prasmanan',
    'Jl. Raya Sutorejo No.74, Dukuh Sutorejo, Mulyorejo, Surabaya',
    '+62 813-9215-1805',
    '',
    'Sutorejo, Mulyorejo, Surabaya',
    'Setiap hari 06.00-20.00',
    true, false, 4.5, 0, -7.2615616, 112.7883986, NULL
  )
ON CONFLICT (id) DO UPDATE SET
  nama_umkm = EXCLUDED.nama_umkm,
  deskripsi = EXCLUDED.deskripsi,
  kategori = EXCLUDED.kategori,
  alamat = EXCLUDED.alamat,
  no_hp = EXCLUDED.no_hp,
  pemilik = EXCLUDED.pemilik,
  area = EXCLUDED.area,
  jam_buka = EXCLUDED.jam_buka,
  halal = EXCLUDED.halal,
  rating = EXCLUDED.rating,
  lat = EXCLUDED.lat,
  lng = EXCLUDED.lng;

INSERT INTO public.products (
  id, umkm_id, nama_produk, deskripsi, harga, kategori, label_diet,
  stok, kuota_harian, porsi_didanai, target_porsi, tersedia,
  waktu_masak, batas_layak, jam_ambil, foto_url
) VALUES
  -- 1. Warung KANE
  ('20000000-0000-4000-8000-000000000101', '10000000-0000-4000-8000-000000000001', 'Paket Nasi + Ayam Katsu + Tempe Tahu', 'Paket donasi disarankan dari Warung KANE: nasi hangat, ayam katsu renyah, tempe tahu mix, dan es teh. Harga acuan ulasan sekitar Rp8-12 rb.', 10000, 'Nasi Box', 'Halal', 20, 30, 12, 30, true, '08.00 WIB', '19.30 WIB', '09.00 – 19.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000102', '10000000-0000-4000-8000-000000000001', 'Ayam Katsu', 'Menu favorit Warung KANE Keputih berupa ayam katsu goreng krispi dengan nasi hangat dan sambal.', 10000, 'Nasi Box', 'Halal', 18, 25, 10, 25, true, '08.00 WIB', '19.30 WIB', '09.00 – 19.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000103', '10000000-0000-4000-8000-000000000001', 'Tempe Tahu Mix + Es Teh', 'Lauk hemat tempe tahu mix dengan nasi dan es teh segar khas Warung KANE.', 8000, 'Sayur & Lauk', 'Halal', 15, 20, 8, 20, true, '08.00 WIB', '19.30 WIB', '09.00 – 19.00 WIB', NULL),

  -- 2. Warung Emak Keputih
  ('20000000-0000-4000-8000-000000000201', '10000000-0000-4000-8000-000000000002', 'Nasi Ayam Tepung + 1 Sayur', 'Paket donasi disarankan: nasi hangat, ayam goreng tepung, dan 1 pilihan sayur rumahan. Harga acuan ulasan sekitar Rp15 rb.', 15000, 'Nasi Box', 'Halal', 15, 25, 10, 25, true, '07.00 WIB', '15.00 WIB', '08.00 – 14.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000000202', '10000000-0000-4000-8000-000000000002', 'Nasi Aneka Sayur (Tauge dll)', 'Nasi dengan aneka sayur rumahan segar seperti tumis tauge dan sayur harian Warung Emak.', 12000, 'Sayur & Lauk', 'Vegetarian', 15, 20, 8, 20, true, '07.00 WIB', '15.00 WIB', '08.00 – 14.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000000203', '10000000-0000-4000-8000-000000000002', 'Nasi Lauk Ikan + Sayur', 'Nasi hangat dengan lauk ikan goreng/bumbu dan pilihan sayur harian.', 14000, 'Sayur & Lauk', 'Halal', 12, 20, 7, 20, true, '07.00 WIB', '15.00 WIB', '08.00 – 14.30 WIB', NULL),

  -- 3. Warung Mbak Fanie's
  ('20000000-0000-4000-8000-000000000301', '10000000-0000-4000-8000-000000000003', 'Nasi + 1 Lauk + 1 Sayur', 'Paket hemat Warung Mbak Fanie''s Keputih Timur: nasi putih, 1 lauk, dan 1 sayur. Harga acuan ulasan sekitar Rp10 rb.', 10000, 'Nasi Box', 'Halal', 20, 30, 14, 30, true, '06.00 WIB', '21.00 WIB', '07.00 – 21.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000302', '10000000-0000-4000-8000-000000000003', 'Paket Lengkap + Minum', 'Paket donasi disarankan: nasi, lauk, sayur rumahan, dan minuman (di bawah Rp15 rb menurut ulasan).', 13000, 'Nasi Box', 'Halal', 18, 25, 11, 25, true, '06.00 WIB', '21.00 WIB', '07.00 – 21.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000303', '10000000-0000-4000-8000-000000000003', 'Aneka Lauk & Sayur Pilihan', 'Pilihan menu harian lauk dan sayur rumahan Warung Mbak Fanie''s.', 10000, 'Sayur & Lauk', 'Halal', 15, 20, 9, 20, true, '06.00 WIB', '21.00 WIB', '07.00 – 21.00 WIB', NULL),

  -- 4. Warung Bu Mar (Ibuk Marsiati)
  ('20000000-0000-4000-8000-000000000401', '10000000-0000-4000-8000-000000000004', 'Nasi + Lauk Pilihan + Es Teh Jumbo', 'Paket donasi disarankan dari Warung Bu Mar Gebang Putih: nasi prasmanan, lauk pilihan, dan es teh jumbo (sekitar Rp6-10 rb).', 8000, 'Nasi Box', 'Halal', 25, 40, 18, 40, true, '06.00 WIB', '21.00 WIB', '07.00 – 21.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000402', '10000000-0000-4000-8000-000000000004', 'Nasi + Lauk Pilihan Prasmanan', 'Nasi prasmanan hangat dengan aneka lauk harian yang bisa dipilih sesuai ketersediaan.', 8000, 'Sayur & Lauk', 'Halal', 20, 30, 15, 30, true, '06.00 WIB', '21.00 WIB', '07.00 – 21.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000403', '10000000-0000-4000-8000-000000000004', 'Es Teh Jumbo Segar', 'Es teh ukuran jumbo favorit pelanggan Warung Bu Mar untuk pelengkap paket makanan.', 5000, 'Sarapan', 'Vegetarian', 30, 40, 12, 40, true, '06.00 WIB', '21.00 WIB', '07.00 – 21.00 WIB', NULL),

  -- 5. Warung Nasi Campur Pak Rohim
  ('20000000-0000-4000-8000-000000000501', '10000000-0000-4000-8000-000000000005', 'Nasi Krengsengan Bebek', 'Menu andalan Warung Pak Rohim Mulyorejo: nasi hangat dengan krengsengan bebek berbumbu gurih (acuan Rp15 rb).', 15000, 'Nasi Box', 'Halal', 15, 25, 9, 25, true, '06.00 WIB', '19.30 WIB', '07.00 – 19.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000502', '10000000-0000-4000-8000-000000000005', 'Nasi Krengsengan Daging Sapi + Lodeh', 'Paket donasi disarankan: nasi, krengsengan daging sapi, dan sayur lodeh hangat.', 15000, 'Sayur & Lauk', 'Halal', 14, 25, 10, 25, true, '06.00 WIB', '19.30 WIB', '07.00 – 19.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000503', '10000000-0000-4000-8000-000000000005', 'Nasi Gule Hangat', 'Nasi campur kuah gule rempah hangat khas Warung Pak Rohim.', 15000, 'Sayur & Lauk', 'Halal', 12, 20, 7, 20, true, '06.00 WIB', '19.30 WIB', '07.00 – 19.00 WIB', NULL),

  -- 6. Mie Ayam Nusantara
  ('20000000-0000-4000-8000-000000000601', '10000000-0000-4000-8000-000000000006', 'Mie Ayam Original', 'Mie ayam ekonomis favorit di Gebang Lor (886 ulasan Google). Harga acuan ulasan sekitar Rp7 rb.', 7000, 'Mie & Bakso', 'Halal', 25, 40, 20, 40, true, '11.00 WIB', '22.30 WIB', '11.30 – 22.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000602', '10000000-0000-4000-8000-000000000006', 'Mie Ayam + Ceker Ayam', 'Paket donasi disarankan: mie ayam gurih ditambah ceker ayam empuk.', 10000, 'Mie & Bakso', 'Halal', 20, 30, 15, 30, true, '11.00 WIB', '22.30 WIB', '11.30 – 22.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000603', '10000000-0000-4000-8000-000000000006', 'Mie Ayam + Telur Puyuh', 'Mie ayam dengan tambahan sate/lauk telur puyuh bergizi.', 10000, 'Mie & Bakso', 'Halal', 18, 30, 12, 30, true, '11.00 WIB', '22.30 WIB', '11.30 – 22.00 WIB', NULL),

  -- 7. Pangsit Mie Ayam Jakarta Bu Tin
  ('20000000-0000-4000-8000-000000000701', '10000000-0000-4000-8000-000000000007', 'Mie Ayam Jakarta + Es Jeruk', 'Paket donasi disarankan: pangsit mie ayam Jakarta dan es jeruk segar (acuan Rp15 rb/paket).', 15000, 'Mie & Bakso', 'Halal', 16, 25, 11, 25, true, '11.00 WIB', '20.30 WIB', '11.30 – 20.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000702', '10000000-0000-4000-8000-000000000007', 'Mie Ayam Jamur Spesial', 'Mie ayam Jakarta dengan topping jamur gurih dan kuah kaldu hangat.', 15000, 'Mie & Bakso', 'Halal', 14, 20, 9, 20, true, '11.00 WIB', '20.30 WIB', '11.30 – 20.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000703', '10000000-0000-4000-8000-000000000007', 'Mie Ayam Jakarta Regular', 'Pangsit mie ayam Jakarta porsi reguler dengan sayur sawi dan pangsit renyah.', 12000, 'Mie & Bakso', 'Halal', 15, 25, 10, 25, true, '11.00 WIB', '20.30 WIB', '11.30 – 20.00 WIB', NULL),

  -- 8. Bakso & Mie Ayam Restu
  ('20000000-0000-4000-8000-000000000801', '10000000-0000-4000-8000-000000000008', 'Mie Ayam Ceker', 'Paket donasi disarankan dari Bakso & Mie Ayam Restu Kejawan Gebang (acuan ulasan Rp12 rb).', 12000, 'Mie & Bakso', 'Halal', 16, 25, 10, 25, true, '12.00 WIB', '21.30 WIB', '12.30 – 21.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000802', '10000000-0000-4000-8000-000000000008', 'Bakso Kuah Hangat', 'Bakso sapi hangat lengkap dengan mie, tahu, dan kuah kaldu gurih.', 12000, 'Mie & Bakso', 'Halal', 15, 25, 9, 25, true, '12.00 WIB', '21.30 WIB', '12.30 – 21.00 WIB', NULL),
  ('20000000-0000-4000-8000-000000000803', '10000000-0000-4000-8000-000000000008', 'Mie Ayam Original', 'Mie ayam porsi mengenyangkan dengan topping ayam kecap dan sawi.', 10000, 'Mie & Bakso', 'Halal', 15, 20, 8, 20, true, '12.00 WIB', '21.30 WIB', '12.30 – 21.00 WIB', NULL),

  -- 9. Nasi Uduk Mbak Utami Khas Cianjur
  ('20000000-0000-4000-8000-000000000901', '10000000-0000-4000-8000-000000000009', 'Nasi Uduk Komplit Ayam Goreng', 'Paket donasi disarankan: nasi uduk khas Cianjur, tahu, tempe, orek, tauge, mie, ayam goreng, dan kerupuk (acuan Rp12 rb).', 12000, 'Sarapan', 'Halal', 18, 30, 14, 30, true, '06.00 WIB', '11.00 WIB', '06.30 – 10.45 WIB', NULL),
  ('20000000-0000-4000-8000-000000000902', '10000000-0000-4000-8000-000000000009', 'Nasi Uduk Ayam (Non-Goreng)', 'Nasi uduk gurih khas Cianjur dengan lauk ayam bumbu non-goreng dan pelengkap.', 12000, 'Sarapan', 'Halal', 15, 25, 10, 25, true, '06.00 WIB', '11.00 WIB', '06.30 – 10.45 WIB', NULL),
  ('20000000-0000-4000-8000-000000000903', '10000000-0000-4000-8000-000000000009', 'Nasi Uduk Campur / Geprek', 'Nasi uduk campur atau ayam geprek pedas untuk sarapan pagi di Mulyosari.', 12000, 'Sarapan', 'Halal', 14, 25, 9, 25, true, '06.00 WIB', '11.00 WIB', '06.30 – 10.45 WIB', NULL),

  -- 10. Nasi Uduk Bu Yani
  ('20000000-0000-4000-8000-000000001001', '10000000-0000-4000-8000-000000000010', 'Nasi Uduk Ayam + Minum', 'Paket donasi disarankan dari Nasi Uduk Bu Yani Kalisari: nasi uduk ayam hangat dan minum (acuan Rp16-17 rb).', 16000, 'Sarapan', 'Halal', 15, 25, 10, 25, true, '06.00 WIB', '14.00 WIB', '06.30 – 13.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001002', '10000000-0000-4000-8000-000000000010', 'Bubur Ayam Hangat', 'Bubur ayam lembut dengan suwiran ayam dan taburan gurih (acuan ulasan sekitar Rp13 rb).', 13000, 'Sarapan', 'Halal', 15, 25, 11, 25, true, '06.00 WIB', '14.00 WIB', '06.30 – 13.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001003', '10000000-0000-4000-8000-000000000010', 'Nasi Uduk + Es Teh Labu / Rosella', 'Nasi uduk dipadukan minuman khas es teh labu atau rosella segar.', 16000, 'Sarapan', 'Halal', 12, 20, 8, 20, true, '06.00 WIB', '14.00 WIB', '06.30 – 13.30 WIB', NULL),

  -- 11. Warung Pecel Ponorogo Pak Amin
  ('20000000-0000-4000-8000-000000001101', '10000000-0000-4000-8000-000000000011', 'Nasi Pecel + Telur', 'Paket donasi disarankan dari Warung Pak Amin Mulyorejo: nasi pecel bumbu kacang Ponorogo + telur (acuan Rp17.500).', 17500, 'Sayur & Lauk', 'Halal', 16, 25, 11, 25, true, '07.00 WIB', '16.30 WIB', '07.30 – 16.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001102', '10000000-0000-4000-8000-000000000011', 'Nasi Pecel + Bandeng', 'Nasi pecel Ponorogo sayur segar dengan lauk bandeng gurih.', 17500, 'Sayur & Lauk', 'Halal', 14, 25, 9, 25, true, '07.00 WIB', '16.30 WIB', '07.30 – 16.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001103', '10000000-0000-4000-8000-000000000011', 'Nasi Rawon Hangat', 'Nasi rawon kuah kluwek khas Jawa Timur dengan tauge dan sambal.', 17500, 'Nasi Box', 'Halal', 12, 20, 8, 20, true, '07.00 WIB', '16.30 WIB', '07.30 – 16.30 WIB', NULL),

  -- 12. Masakan Padang Cahaya Minang
  ('20000000-0000-4000-8000-000000001201', '10000000-0000-4000-8000-000000000012', 'Paket Nasi Padang Ayam Goreng + Es Teh Jumbo', 'Paket donasi disarankan: nasi padang, ayam goreng, mendoan, peyek, dan es teh jumbo (acuan ulasan Rp18 rb).', 18000, 'Nasi Box', 'Halal', 18, 30, 14, 30, true, '09.00 WIB', '20.30 WIB', '09.30 – 20.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001202', '10000000-0000-4000-8000-000000000012', 'Nasi Padang Lauk Telur', 'Nasi padang dengan lauk telur balado/dadar, kuah gulai, dan daun singkong.', 14000, 'Nasi Box', 'Halal', 15, 25, 10, 25, true, '09.00 WIB', '20.30 WIB', '09.30 – 20.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001203', '10000000-0000-4000-8000-000000000012', 'Nasi Padang + Mendoan Crispy', 'Nasi padang lengkap dengan tempe mendoan crispy dan sambal ijo.', 15000, 'Nasi Box', 'Halal', 15, 20, 9, 20, true, '09.00 WIB', '20.30 WIB', '09.30 – 20.30 WIB', NULL),

  -- 13. WAPO Prasmanan
  ('20000000-0000-4000-8000-000000001301', '10000000-0000-4000-8000-000000000013', 'Nasi + Ayam + 1 Sayur', 'Paket donasi disarankan dari WAPO Prasmanan Sutorejo (acuan ulasan sekitar Rp13-17 rb).', 15000, 'Nasi Box', 'Halal', 20, 30, 13, 30, true, '06.00 WIB', '19.30 WIB', '07.00 – 19.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001302', '10000000-0000-4000-8000-000000000013', 'Nasi + Ikan + Sayur', 'Nasi prasmanan hangat dengan lauk ikan goreng/bumbu dan sayur rumahan.', 14000, 'Sayur & Lauk', 'Halal', 16, 25, 10, 25, true, '06.00 WIB', '19.30 WIB', '07.00 – 19.30 WIB', NULL),
  ('20000000-0000-4000-8000-000000001303', '10000000-0000-4000-8000-000000000013', 'Nasi + Aneka Sayur Rumahan', 'Nasi prasmanan dengan aneka pilihan sayur harian khas WAPO Prasmanan.', 13000, 'Sayur & Lauk', 'Vegetarian', 15, 25, 9, 25, true, '06.00 WIB', '19.30 WIB', '07.00 – 19.30 WIB', NULL)
ON CONFLICT (id) DO UPDATE SET
  umkm_id = EXCLUDED.umkm_id,
  nama_produk = EXCLUDED.nama_produk,
  deskripsi = EXCLUDED.deskripsi,
  harga = EXCLUDED.harga,
  kategori = EXCLUDED.kategori,
  label_diet = EXCLUDED.label_diet,
  stok = EXCLUDED.stok,
  kuota_harian = EXCLUDED.kuota_harian,
  porsi_didanai = EXCLUDED.porsi_didanai,
  target_porsi = EXCLUDED.target_porsi,
  tersedia = EXCLUDED.tersedia,
  waktu_masak = EXCLUDED.waktu_masak,
  batas_layak = EXCLUDED.batas_layak,
  jam_ambil = EXCLUDED.jam_ambil;

-- Foto asli tiap UMKM dari Google Maps (disimpan sebagai aset lokal untuk keandalan di web & mobile).
UPDATE public.umkm SET foto_url = CASE id
  WHEN '10000000-0000-4000-8000-000000000001' THEN 'assets/images/umkm/01_warung_kane.jpg'
  WHEN '10000000-0000-4000-8000-000000000002' THEN 'assets/images/umkm/02_warung_emak_keputih.jpg'
  WHEN '10000000-0000-4000-8000-000000000003' THEN 'assets/images/umkm/03_warung_mbak_fanies.jpg'
  WHEN '10000000-0000-4000-8000-000000000004' THEN 'assets/images/umkm/04_warung_bu_mar.jpg'
  WHEN '10000000-0000-4000-8000-000000000005' THEN 'assets/images/umkm/05_warung_pak_rohim.jpg'
  WHEN '10000000-0000-4000-8000-000000000006' THEN 'assets/images/umkm/06_mie_ayam_nusantara.jpg'
  WHEN '10000000-0000-4000-8000-000000000007' THEN 'assets/images/umkm/07_mie_ayam_bu_tin.jpg'
  WHEN '10000000-0000-4000-8000-000000000008' THEN 'assets/images/umkm/08_bakso_mie_restu.jpg'
  WHEN '10000000-0000-4000-8000-000000000009' THEN 'assets/images/umkm/09_nasi_uduk_mbak_utami.jpg'
  WHEN '10000000-0000-4000-8000-000000000010' THEN 'assets/images/umkm/10_nasi_uduk_bu_yani.jpg'
  WHEN '10000000-0000-4000-8000-000000000011' THEN 'assets/images/umkm/11_pecel_pak_amin.jpg'
  WHEN '10000000-0000-4000-8000-000000000012' THEN 'assets/images/umkm/12_padang_cahaya_minang.jpg'
  WHEN '10000000-0000-4000-8000-000000000013' THEN 'assets/images/umkm/13_wapo_prasmanan.jpg'
  ELSE foto_url
END
WHERE id IN (
  '10000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000005','10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007','10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009','10000000-0000-4000-8000-000000000010',
  '10000000-0000-4000-8000-000000000011','10000000-0000-4000-8000-000000000012',
  '10000000-0000-4000-8000-000000000013'
);

UPDATE public.products p
SET foto_url = u.foto_url
FROM public.umkm u
WHERE p.umkm_id = u.id AND u.foto_url LIKE 'assets/images/umkm/%';
