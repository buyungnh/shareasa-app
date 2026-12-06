-- Seed 8 UMKM tambahan dari daftar 21 UMKM Surabaya Timur (termasuk Rumah Makan Goyang Lidah,
-- Warung Mbak Sieh, Warung Nasi Luweh dekat UNAIR Kampus B, dll.) beserta foto Google Maps asli
-- dan estimasi harga acuan terjangkau (konfirmasi ke UMKM saat penyaluran).

INSERT INTO public.umkm (
  id, nama_umkm, deskripsi, kategori, alamat, no_hp, pemilik, area,
  jam_buka, halal, terverifikasi, rating, total_tersalurkan, lat, lng, foto_url
) VALUES
  (
    '10000000-0000-4000-8000-000000000014',
    'Warung Mbak Sieh',
    'Warung makan & katering rumahan murah dan sehat di Keputih dekat ITS. Menerima pesanan tumpeng & katering harian (142 ulasan Google). Harga merupakan perkiraan terjangkau, konfirmasi langsung ke UMKM. Place ID: ChIJK2cOCXL61y0RRjOFU3H1l1Y.',
    'Nasi Box & Katering',
    'Jl. Keputih Gg. II C No.7, Keputih, Sukolilo, Surabaya',
    '+62 812-3848-6361',
    'Mbak Sieh',
    'Keputih, Sukolilo, Surabaya',
    'Setiap hari 07.00-20.00',
    true, false, 4.5, 0, -7.2886338, 112.7992839, 'assets/images/umkm/14_warung_mbak_sieh.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000015',
    'Warung Sederhana Gebang Wetan',
    'Warung masakan Gresik buka sangat pagi (02.00-15.00) dengan banyak pilihan lauk & sayur, disebut paling murah di Gebang (160 ulasan Google). Harga perkiraan terjangkau. Place ID: ChIJOQKfxxX61y0Rh-4pQwYLIxs.',
    'Warung Makan',
    'Jl. Gebang Wetan No.1, Gebang Putih, Sukolilo, Surabaya',
    '',
    '',
    'Gebang Putih, Sukolilo, Surabaya',
    'Setiap hari 02.00-15.00',
    true, false, 4.9, 0, -7.2806695, 112.7887335, 'assets/images/umkm/15_warung_sederhana_gebang.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000016',
    'Warung Bu Rohman',
    'Warung makan & katering di Tegal Mulyorejo Baru, menerima pesanan nasi box yang bisa disesuaikan, terjangkau untuk mahasiswa (71 ulasan Google). Harga perkiraan terjangkau. Place ID: ChIJze83sRD61y0RXoajAHSj5oM.',
    'Nasi Box & Katering',
    'Jl. Tegal Mulyorejo Baru No.82, Kejawaan Putih Tambak, Mulyorejo, Surabaya',
    '+62 822-5746-9698',
    'Bu Rohman',
    'Mulyorejo, Surabaya',
    'Setiap hari 09.00-21.00',
    true, false, 4.8, 0, -7.275229, 112.793145, 'assets/images/umkm/16_warung_bu_rohman.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000017',
    'Warung Nasi Bu Risa',
    'Warung nasi campur dan penyetan terjangkau di Tegal Mulyorejo Baru (68 ulasan Google). Harga perkiraan terjangkau. Place ID: ChIJqR6juxD61y0RXUkMMybI19Y.',
    'Nasi Campur',
    'Jl. Tegal Mulyorejo Baru No.90A, Kejawaan Putih Tambak, Mulyorejo, Surabaya',
    '+62 812-3411-2204',
    'Bu Risa',
    'Mulyorejo, Surabaya',
    'Setiap hari 07.00-21.00',
    true, false, 4.3, 0, -7.2752693, 112.7935602, 'assets/images/umkm/17_warung_nasi_bu_risa.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000018',
    'Mie Ayam Barokah Mas Teguh',
    'Warung mie ayam populer di Jl. Raya Manyar Baratajaya Gubeng dengan topping ceker dan bakso (97 ulasan Google). Harga perkiraan terjangkau. Place ID: ChIJkdzZRHT71y0RsQH4r2U28M8.',
    'Mie Ayam',
    'Jl. Raya Manyar No.50, Baratajaya, Gubeng, Surabaya',
    '+62 821-4459-6384',
    'Mas Teguh',
    'Baratajaya, Gubeng, Surabaya',
    'Setiap hari 11.00-21.00',
    true, false, 4.8, 0, -7.292158, 112.762372, 'assets/images/umkm/18_mie_ayam_mas_teguh.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000019',
    'Rumah Makan Goyang Lidah',
    'Rumah makan nasi Padang porsi besar dan harga bagus di Jl. Arief Rahman Hakim Keputih dekat ITS (495 ulasan Google). Paket donasi disarankan: Nasi padang + gulai ikan + sayur. Place ID: ChIJ8Ws_w2361y0RY43hrGWKgPs.',
    'Nasi Padang',
    'Jl. Arief Rahman Hakim No.54, Keputih, Sukolilo, Surabaya',
    '+62 821-6971-1154',
    '',
    'Keputih, Sukolilo, Surabaya',
    'Setiap hari 09.00-21.30',
    true, false, 4.5, 0, -7.2901958, 112.7973534, 'assets/images/umkm/19_rm_goyang_lidah.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000020',
    'Warung Ijo Menur Pumpungan',
    'Warung makan murah di Menur Pumpungan Sukolilo, cocok untuk sarapan dengan menu rawon, gule kambing, dan kare ayam (491 ulasan Google). Harga perkiraan terjangkau. Place ID: ChIJB1B1Nq371y0RNHjqOZlu4Vc.',
    'Warung Makan',
    'Gg. Masjid, Menur Pumpungan, Sukolilo, Surabaya',
    '',
    '',
    'Menur Pumpungan, Sukolilo, Surabaya',
    'Setiap hari 06.00-17.30',
    true, false, 4.4, 0, -7.2974783, 112.7624462, 'assets/images/umkm/20_warung_ijo_menur.jpg'
  ),
  (
    '10000000-0000-4000-8000-000000000021',
    'Warung Nasi Luweh',
    'Warung masakan rumahan murah dekat UNAIR Kampus B (Gubeng Kertajaya, Airlangga) dengan menu nasi ayam goreng, sayur asem, dan telur gimbal (156 ulasan Google). Place ID: ChIJqaKrcwD71y0RsBpF3u_GIME.',
    'Masakan Rumahan',
    'Jl. Gubeng Kertajaya VII H No.14, Airlangga, Gubeng, Surabaya',
    '+62 821-1551-1327',
    '',
    'Airlangga, Gubeng, Surabaya',
    'Sen-Sab 10.00-20.00, Minggu 09.30-18.00',
    true, false, 4.8, 0, -7.2740744, 112.7557765, 'assets/images/umkm/21_warung_nasi_luweh.jpg'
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
  lng = EXCLUDED.lng,
  foto_url = EXCLUDED.foto_url;

INSERT INTO public.products (
  id, umkm_id, nama_produk, deskripsi, harga, kategori, label_diet,
  stok, kuota_harian, porsi_didanai, target_porsi, tersedia,
  waktu_masak, batas_layak, jam_ambil, foto_url
) VALUES
  -- 14. Warung Mbak Sieh
  ('20000000-0000-4000-8000-000000001401', '10000000-0000-4000-8000-000000000014', 'Katering Makan Harian (Nasi + Lauk + Sayur)', 'Paket katering harian murah dan sehat dari Warung Mbak Sieh Keputih (estimasi harga, konfirmasi ke UMKM).', 13000, 'Nasi Box', 'Halal', 20, 30, 12, 30, true, '07.00 WIB', '19.30 WIB', '08.00 – 19.00 WIB', 'assets/images/umkm/14_warung_mbak_sieh.jpg'),
  ('20000000-0000-4000-8000-000000001402', '10000000-0000-4000-8000-000000000014', 'Masakan Rumahan (Nasi, Lauk, Sayur)', 'Masakan rumahan harian sehat khas Warung Mbak Sieh.', 12000, 'Sayur & Lauk', 'Halal', 18, 25, 10, 25, true, '07.00 WIB', '19.30 WIB', '08.00 – 19.00 WIB', 'assets/images/umkm/14_warung_mbak_sieh.jpg'),
  ('20000000-0000-4000-8000-000000001403', '10000000-0000-4000-8000-000000000014', 'Nasi Tumpeng Pesanan (Per Porsi)', 'Paket nasi tumpeng pesanan khusus untuk donasi rombongan/panti (konfirmasi menu & harga ke UMKM).', 15000, 'Nasi Box', 'Halal', 15, 25, 9, 25, true, '07.00 WIB', '19.30 WIB', '08.00 – 19.00 WIB', 'assets/images/umkm/14_warung_mbak_sieh.jpg'),

  -- 15. Warung Sederhana Gebang Wetan
  ('20000000-0000-4000-8000-000000001501', '10000000-0000-4000-8000-000000000015', 'Nasi Campur + Ayam Goreng + Telur Dadar', 'Paket donasi disarankan dari Warung Sederhana Gebang Wetan (masakan Gresik, estimasi harga terjangkau).', 13000, 'Nasi Box', 'Halal', 20, 30, 14, 30, true, '03.00 WIB', '14.30 WIB', '05.00 – 14.30 WIB', 'assets/images/umkm/15_warung_sederhana_gebang.jpg'),
  ('20000000-0000-4000-8000-000000001502', '10000000-0000-4000-8000-000000000015', 'Nasi Campur Masakan Gresik', 'Nasi campur hangat aneka lauk dan sayur khas Gresik.', 10000, 'Nasi Box', 'Halal', 20, 30, 12, 30, true, '03.00 WIB', '14.30 WIB', '05.00 – 14.30 WIB', 'assets/images/umkm/15_warung_sederhana_gebang.jpg'),
  ('20000000-0000-4000-8000-000000001503', '10000000-0000-4000-8000-000000000015', 'Nasi Telur Dadar + Sayur', 'Paket sarapan hemat nasi, telur dadar, dan pilihan sayur rumahan.', 9000, 'Sarapan', 'Halal', 18, 25, 11, 25, true, '03.00 WIB', '14.30 WIB', '05.00 – 14.30 WIB', 'assets/images/umkm/15_warung_sederhana_gebang.jpg'),

  -- 16. Warung Bu Rohman
  ('20000000-0000-4000-8000-000000001601', '10000000-0000-4000-8000-000000000016', 'Nasi Box Katering (Bisa Disesuaikan)', 'Paket nasi box katering yang bisa disesuaikan kebutuhan donasi dari Warung Bu Rohman Mulyorejo.', 14000, 'Nasi Box', 'Halal', 20, 30, 13, 30, true, '09.00 WIB', '20.30 WIB', '09.30 – 20.00 WIB', 'assets/images/umkm/16_warung_bu_rohman.jpg'),
  ('20000000-0000-4000-8000-000000001602', '10000000-0000-4000-8000-000000000016', 'Nasi Pecel Rumahan', 'Nasi pecel sayur segar dengan bumbu kacang rumahan Warung Bu Rohman.', 11000, 'Sayur & Lauk', 'Vegetarian', 15, 25, 9, 25, true, '09.00 WIB', '20.30 WIB', '09.30 – 20.00 WIB', 'assets/images/umkm/16_warung_bu_rohman.jpg'),
  ('20000000-0000-4000-8000-000000001603', '10000000-0000-4000-8000-000000000016', 'Masakan Rumahan Harian', 'Nasi dengan pilihan lauk dan sayur rumahan harian.', 12000, 'Sayur & Lauk', 'Halal', 16, 25, 10, 25, true, '09.00 WIB', '20.30 WIB', '09.30 – 20.00 WIB', 'assets/images/umkm/16_warung_bu_rohman.jpg'),

  -- 17. Warung Nasi Bu Risa
  ('20000000-0000-4000-8000-000000001701', '10000000-0000-4000-8000-000000000017', 'Nasi Campur Rumahan', 'Nasi campur ekonomis dengan pilihan lauk harian Warung Nasi Bu Risa Mulyorejo.', 12000, 'Nasi Box', 'Halal', 16, 25, 10, 25, true, '07.00 WIB', '20.30 WIB', '08.00 – 20.00 WIB', 'assets/images/umkm/17_warung_nasi_bu_risa.jpg'),
  ('20000000-0000-4000-8000-000000001702', '10000000-0000-4000-8000-000000000017', 'Nasi Penyetan Lauk Pilihan', 'Nasi penyetan hangat dengan sambal segar dan lalapan.', 14000, 'Nasi Box', 'Halal', 15, 25, 9, 25, true, '07.00 WIB', '20.30 WIB', '08.00 – 20.00 WIB', 'assets/images/umkm/17_warung_nasi_bu_risa.jpg'),
  ('20000000-0000-4000-8000-000000001703', '10000000-0000-4000-8000-000000000017', 'Paket Nasi Campur + Es Teh', 'Paket hemat nasi campur lengkap dengan es teh.', 13000, 'Nasi Box', 'Halal', 15, 20, 8, 20, true, '07.00 WIB', '20.30 WIB', '08.00 – 20.00 WIB', 'assets/images/umkm/17_warung_nasi_bu_risa.jpg'),

  -- 18. Mie Ayam Barokah Mas Teguh
  ('20000000-0000-4000-8000-000000001801', '10000000-0000-4000-8000-000000000018', 'Mie Ayam + Ceker Ayam', 'Paket donasi disarankan dari Mie Ayam Barokah Mas Teguh Baratajaya Gubeng.', 13000, 'Mie & Bakso', 'Halal', 18, 25, 12, 25, true, '11.00 WIB', '20.30 WIB', '11.30 – 20.00 WIB', 'assets/images/umkm/18_mie_ayam_mas_teguh.jpg'),
  ('20000000-0000-4000-8000-000000001802', '10000000-0000-4000-8000-000000000018', 'Mie Ayam Original', 'Mie ayam gurih dengan potongan daging ayam berbumbu dan sawi segar.', 11000, 'Mie & Bakso', 'Halal', 20, 30, 14, 30, true, '11.00 WIB', '20.30 WIB', '11.30 – 20.00 WIB', 'assets/images/umkm/18_mie_ayam_mas_teguh.jpg'),
  ('20000000-0000-4000-8000-000000001803', '10000000-0000-4000-8000-000000000018', 'Mie Ayam + Bakso', 'Mie ayam hangat dengan tambahan bakso sapi kenyal.', 14000, 'Mie & Bakso', 'Halal', 15, 25, 10, 25, true, '11.00 WIB', '20.30 WIB', '11.30 – 20.00 WIB', 'assets/images/umkm/18_mie_ayam_mas_teguh.jpg'),

  -- 19. Rumah Makan Goyang Lidah
  ('20000000-0000-4000-8000-000000001901', '10000000-0000-4000-8000-000000000019', 'Nasi Padang + Gulai Ikan + Sayur Nangka', 'Paket donasi disarankan dari RM Goyang Lidah Keputih: porsi besar dengan gulai ikan dan sayur nangka.', 15000, 'Nasi Box', 'Halal', 20, 30, 15, 30, true, '09.00 WIB', '21.00 WIB', '09.30 – 21.00 WIB', 'assets/images/umkm/19_rm_goyang_lidah.jpg'),
  ('20000000-0000-4000-8000-000000001902', '10000000-0000-4000-8000-000000000019', 'Nasi Padang Topping Crispy', 'Nasi padang hangat khas RM Goyang Lidah dengan topping kremesan crispy dan kuah gulai.', 15000, 'Nasi Box', 'Halal', 18, 25, 12, 25, true, '09.00 WIB', '21.00 WIB', '09.30 – 21.00 WIB', 'assets/images/umkm/19_rm_goyang_lidah.jpg'),
  ('20000000-0000-4000-8000-000000001903', '10000000-0000-4000-8000-000000000019', 'Nasi Padang Sayur Nangka & Lauk', 'Nasi padang dengan sayur nangka gurih, daun singkong, sambal ijo, dan lauk pilihan.', 13000, 'Sayur & Lauk', 'Halal', 16, 25, 10, 25, true, '09.00 WIB', '21.00 WIB', '09.30 – 21.00 WIB', 'assets/images/umkm/19_rm_goyang_lidah.jpg'),

  -- 20. Warung Ijo Menur Pumpungan
  ('20000000-0000-4000-8000-000000002001', '10000000-0000-4000-8000-000000000020', 'Nasi Kare Ayam', 'Paket donasi disarankan dari Warung Ijo Menur Pumpungan: nasi kare ayam gurih cocok untuk sarapan & makan siang.', 14000, 'Nasi Box', 'Halal', 18, 30, 13, 30, true, '06.00 WIB', '17.00 WIB', '06.30 – 17.00 WIB', 'assets/images/umkm/20_warung_ijo_menur.jpg'),
  ('20000000-0000-4000-8000-000000002002', '10000000-0000-4000-8000-000000000020', 'Nasi Rawon Hangat', 'Nasi rawon kuah kluwek khas Surabaya dengan tauge pendek dan sambal.', 15000, 'Nasi Box', 'Halal', 16, 25, 11, 25, true, '06.00 WIB', '17.00 WIB', '06.30 – 17.00 WIB', 'assets/images/umkm/20_warung_ijo_menur.jpg'),
  ('20000000-0000-4000-8000-000000002003', '10000000-0000-4000-8000-000000000020', 'Nasi Gule Kambing', 'Nasi dengan kuah gule kambing rempah khas Warung Ijo Menur Pumpungan.', 17000, 'Sayur & Lauk', 'Halal', 12, 20, 8, 20, true, '06.00 WIB', '17.00 WIB', '06.30 – 17.00 WIB', 'assets/images/umkm/20_warung_ijo_menur.jpg'),

  -- 21. Warung Nasi Luweh
  ('20000000-0000-4000-8000-000000002101', '10000000-0000-4000-8000-000000000021', 'Nasi Ayam Goreng + Sayur Asem', 'Paket donasi disarankan dari Warung Nasi Luweh dekat UNAIR Kampus B (Gubeng Kertajaya).', 14000, 'Nasi Box', 'Halal', 18, 25, 12, 25, true, '09.30 WIB', '19.30 WIB', '10.00 – 19.30 WIB', 'assets/images/umkm/21_warung_nasi_luweh.jpg'),
  ('20000000-0000-4000-8000-000000002102', '10000000-0000-4000-8000-000000000021', 'Nasi Telur Gimbal + Sayur Asem', 'Menu rumahan murah favorit mahasiswa UNAIR: nasi, telur gimbal, dan sayur asem segar.', 11000, 'Sayur & Lauk', 'Halal', 16, 25, 10, 25, true, '09.30 WIB', '19.30 WIB', '10.00 – 19.30 WIB', 'assets/images/umkm/21_warung_nasi_luweh.jpg'),
  ('20000000-0000-4000-8000-000000002103', '10000000-0000-4000-8000-000000000021', 'Sayur Asem Rumahan + Lauk', 'Nasi hangat dengan sayur asem rumahan dan pilihan lauk harian.', 12000, 'Sayur & Lauk', 'Halal', 15, 20, 9, 20, true, '09.30 WIB', '19.30 WIB', '10.00 – 19.30 WIB', 'assets/images/umkm/21_warung_nasi_luweh.jpg')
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
  jam_ambil = EXCLUDED.jam_ambil,
  foto_url = EXCLUDED.foto_url;
