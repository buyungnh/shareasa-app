import '../models/directory.dart';

/// Data contoh dari dokumen tim "Vendor UMKM & Penerima Donasi Shareasa Surabaya"
/// (sumber lokasi: Google Maps). 57 lembaga penerima dan 47 vendor UMKM.
///
/// Jarak adalah perkiraan jarak jalan dari dokumen tersebut, bukan hasil
/// perhitungan aplikasi. Vendor belum terdaftar sebagai mitra di Shareasa.
abstract final class SurabayaDirectory {
  static const sourceNote =
      'Data contoh dari dokumen tim (lokasi: Google Maps). Lembaga dan vendor belum dikonfirmasi bermitra dengan Shareasa.';

  static const vendors = <DirectoryVendor>[
    // Katering nasi kotak
    DirectoryVendor('k1', 'Dapoer Anjani (Nasi Kotak & Snack Box)', VendorCategory.katering),
    DirectoryVendor('k2', 'Aisya Catering', VendorCategory.katering),
    DirectoryVendor('k3', 'Catering Misiani (Nasi Kotak & Snack Box)', VendorCategory.katering),
    DirectoryVendor('k4', 'Katering Harian Surabaya (Karang Rejo)', VendorCategory.katering),
    DirectoryVendor('k5', 'Dapur Sonia Catering', VendorCategory.katering),
    DirectoryVendor('k6', 'Sego Nyimut (Nasi Kotak & Nasi Box)', VendorCategory.katering),
    DirectoryVendor('k7', 'Mama Rosye Catering', VendorCategory.katering),
    DirectoryVendor('k8', 'Pawonjani Catering Harian', VendorCategory.katering),
    DirectoryVendor('k9', 'Catering Bu Mimin', VendorCategory.katering),
    DirectoryVendor('k10', 'Catering Reswara', VendorCategory.katering),
    // Beras & sembako
    DirectoryVendor('s1', 'Beras Indonesia', VendorCategory.sembako),
    DirectoryVendor('s2', 'Toko Eka Sembako Murah', VendorCategory.sembako),
    DirectoryVendor('s3', 'Agen Sembako Beras & Minyak Ahmad Berkah Sedaya', VendorCategory.sembako),
    DirectoryVendor('s4', 'Toto Gros Sembako', VendorCategory.sembako),
    DirectoryVendor('s5', 'Toko Sembako 58 Bendul Merisi', VendorCategory.sembako),
    DirectoryVendor('s6', 'Toko Sembako Febri Jaya Abadi', VendorCategory.sembako),
    DirectoryVendor('s7', 'Grosir Sembako Toko Nur Makkah', VendorCategory.sembako),
    DirectoryVendor('s8', 'Tambah Jaya Swalayan', VendorCategory.sembako),
    DirectoryVendor('s9', 'Toko Sembako Akmal Jaya', VendorCategory.sembako),
    DirectoryVendor('s10', 'Agen Beras Berkat', VendorCategory.sembako),
    DirectoryVendor('s11', 'Toko JJ Karunia (Supplier Sembako)', VendorCategory.sembako),
    DirectoryVendor('s12', 'Agen Beras Bu Muji (Tiga Putra)', VendorCategory.sembako),
    DirectoryVendor('s13', 'Toko Beras Sumber Makmur Surabaya', VendorCategory.sembako),
    DirectoryVendor('s14', 'Lumbung Makmur (Toko Beras 39)', VendorCategory.sembako),
    DirectoryVendor('s15', 'Toko Wijaya Santoso Sembako', VendorCategory.sembako),
    DirectoryVendor('s16', 'Juragan Beras Surabaya', VendorCategory.sembako),
    // Kurma
    DirectoryVendor('m1', 'Toko Fawwaz Kurma', VendorCategory.kurma),
    DirectoryVendor('m2', 'Toko Tarim', VendorCategory.kurma),
    DirectoryVendor('m3', 'Lawang Agung (Pusat Kurma)', VendorCategory.kurma),
    DirectoryVendor('m4', 'Toko Kurma Jazirah', VendorCategory.kurma),
    DirectoryVendor('m5', 'Toko Pusat Kurma Nur Ali', VendorCategory.kurma),
    // Alat tulis sekolah
    DirectoryVendor('a1', 'Makadata Stationery (Manukan)', VendorCategory.atk),
    DirectoryVendor('a2', 'Luckman Stationery', VendorCategory.atk),
    DirectoryVendor('a3', 'Prima Stationery', VendorCategory.atk),
    DirectoryVendor('a4', 'Paperpen (Grosir ATK)', VendorCategory.atk),
    DirectoryVendor('a5', 'Toko Buku & Alat Tulis Makadata (Dharmahusada)', VendorCategory.atk),
    DirectoryVendor('a6', 'Republik Buku Store', VendorCategory.atk),
    // Konveksi & seragam
    DirectoryVendor('c1', 'Karunia Jaya Konveksi Seragam Sekolah', VendorCategory.konveksi),
    DirectoryVendor('c2', 'Pusat Konveksi Seragam Hana', VendorCategory.konveksi),
    DirectoryVendor('c3', 'Konveksi Seragam Sekolah Ilmyra', VendorCategory.konveksi),
    DirectoryVendor('c4', 'Shika Garment', VendorCategory.konveksi),
    DirectoryVendor('c5', 'Vido Garment', VendorCategory.konveksi),
    DirectoryVendor('c6', 'Sumbu Rayya Busana (Seragam)', VendorCategory.konveksi),
    DirectoryVendor('c7', 'Konveksi Kaos Surabaya (Ngagel)', VendorCategory.konveksi),
    DirectoryVendor('c8', 'Finest Garment', VendorCategory.konveksi),
    DirectoryVendor('c9', 'Anafa Garment', VendorCategory.konveksi),
    DirectoryVendor('c10', 'Graha Konveksindo', VendorCategory.konveksi),
  ];

  static const _pa = RecipientKind.pantiAsuhan;
  static const _pw = RecipientKind.pantiWerdha;
  static const _rs = RecipientKind.rusunawa;

  static const recipients = <RecipientInstitution>[
    RecipientInstitution('pen-01', 'Panti Asuhan Amanah Insan', _pa, 'Tandes', 'Barat',
        'Jl. Manukan Lor III A No.1, Manukan Kulon, Kec. Tandes, Surabaya, Jawa Timur 60185', '+62 822-3001-2746',
        -7.259756, 112.665746,
        [NearestVendor('k1', 9.0), NearestVendor('s1', 4.4), NearestVendor('m1', 11.5), NearestVendor('a1', 1.1), NearestVendor('c1', 3.2)]),
    RecipientInstitution('pen-02', "Panti Asuhan Yatim Piatu Al Mu'min", _pa, 'Lakarsantri', 'Barat',
        'Jl. Wisma Lidah Kulon B No.125, Lidah Kulon, Kec. Lakarsantri, Surabaya, Jawa Timur 60213', '+62 813-3284-0114',
        -7.306474, 112.652901,
        [NearestVendor('k2', 9.0), NearestVendor('s2', 2.8), NearestVendor('m2', 16.6), NearestVendor('a1', 5.9), NearestVendor('c1', 7.7)]),
    RecipientInstitution('pen-03', 'Panti Asuhan Yatim Piatu Darul Aitam Thoriqul Jannah', _pa, 'Pakal', 'Barat',
        'Jl. Benowo Krajan, Benowo, Kec. Pakal, Surabaya, Jawa Timur 60195', '+62 838-4040-7767',
        -7.235740, 112.611145,
        [NearestVendor('k3', 16.9), NearestVendor('s1', 6.2), NearestVendor('m1', 18.6), NearestVendor('a2', 0.6), NearestVendor('c2', 2.3)]),
    RecipientInstitution('pen-04', 'Yayasan Panti Asuhan Sejahtera', _pa, 'Sambikerep', 'Barat',
        'Jl. Sambisari Utara No.1 no.15, Lontar, Kec. Sambikerep, Surabaya, Jawa Timur 60188', '+62 812-3289-367',
        -7.273457, 112.674440,
        [NearestVendor('k1', 8.2), NearestVendor('s3', 5.2), NearestVendor('m2', 11.3), NearestVendor('a1', 1.5), NearestVendor('c3', 4.7)]),
    RecipientInstitution('pen-05', 'Yayasan Yatim Piatu Himmatun Ayat Wonorejo', _pa, 'Tegalsari', 'Pusat',
        'Jl. Wonorejo IV No.96, Wonorejo, Kec. Tegalsari, Surabaya, Jawa Timur 60263', '+62 857-3302-4969',
        -7.270787, 112.730858,
        [NearestVendor('k1', 2.3), NearestVendor('s4', 1.3), NearestVendor('m2', 5.7), NearestVendor('a3', 5.0), NearestVendor('c4', 2.4)]),
    RecipientInstitution('pen-06', 'Graha Yatim Dhuafa (GRAY) Ketintang', _pa, 'Jambangan', 'Selatan',
        'Jl. Ketintang Madya Kecamatan No.131, RT.002/RW.09, Karah, Kec. Jambangan, Surabaya, Jawa Timur 60232',
        '+62 853-4946-8228', -7.317049, 112.722662,
        [NearestVendor('k4', 1.8), NearestVendor('s5', 3.2), NearestVendor('m2', 12.5), NearestVendor('a3', 5.0), NearestVendor('c4', 4.4)]),
    RecipientInstitution('pen-07', "Panti Asuhan 'Aisyiyah Menanggal", _pa, 'Gayungan', 'Selatan',
        'Gg. Moris No.7, Menanggal, Kec. Gayungan, Surabaya, Jawa Timur 60234', '',
        -7.339829, 112.724353,
        [NearestVendor('k5', 1.3), NearestVendor('s6', 2.0), NearestVendor('m2', 15.7), NearestVendor('a4', 6.5), NearestVendor('c5', 6.3)]),
    RecipientInstitution('pen-08', 'Panti Asuhan Al-Ikhlas Ketintang', _pa, 'Wonokromo', 'Selatan',
        'Jl. Ketintang 1 No.30B, Wonokromo, Kec. Wonokromo, Surabaya, Jawa Timur 60243', '+62 31 8290506',
        -7.307984, 112.725717,
        [NearestVendor('k4', 0.6), NearestVendor('s5', 2.4), NearestVendor('m2', 11.1), NearestVendor('a3', 4.0), NearestVendor('c4', 3.0)]),
    RecipientInstitution('pen-09', 'Panti Asuhan Muhammadiyah Pakis', _pa, 'Sawahan', 'Selatan',
        'Jl. Pakis Gn. IB No.05, Pakis, Kec. Sawahan, Surabaya, Jawa Timur 60256', '+62 31 5663209',
        -7.287491, 112.726730,
        [NearestVendor('k4', 2.7), NearestVendor('s7', 1.6), NearestVendor('m2', 8.2), NearestVendor('a3', 3.9), NearestVendor('c4', 0.1)]),
    RecipientInstitution('pen-10', 'Panti Asuhan Nurul Hikmah Sidosermo', _pa, 'Wonocolo', 'Selatan',
        'Gg. 8 No.5, Sidosermo, Kec. Wonocolo, Surabaya, Jawa Timur 60239', '+62 857-3099-9838',
        -7.309215, 112.753632,
        [NearestVendor('k6', 1.5), NearestVendor('s5', 1.7), NearestVendor('m2', 11.2), NearestVendor('a3', 1.6), NearestVendor('c5', 0.3)]),
    RecipientInstitution('pen-11', "Panti Asuhan Putri 'Aisyiyah II", _pa, 'Jambangan', 'Selatan',
        'Jl. Kebonsari Baru No.36 A, Kebonsari, Kec. Jambangan, Surabaya, Jawa Timur 60233', '+62 895-3037-2887',
        -7.327299, 112.718630,
        [NearestVendor('k2', 0.9), NearestVendor('s6', 1.7), NearestVendor('m2', 14.1), NearestVendor('a3', 6.3), NearestVendor('c5', 5.9)]),
    RecipientInstitution('pen-12', "Panti Asuhan Putri 'Aisyiyah Wiyung", _pa, 'Wiyung', 'Selatan',
        'Jl. Wiyung Brantas Permai X No.11, Wiyung, Kec. Wiyung, Surabaya, Jawa Timur 60227', '+62 31 7533859',
        -7.315183, 112.687774,
        [NearestVendor('k2', 3.9), NearestVendor('s2', 4.0), NearestVendor('m2', 14.2), NearestVendor('a1', 7.6), NearestVendor('c4', 7.0)]),
    RecipientInstitution('pen-13', "Panti Asuhan Rif'atus Sholihah", _pa, 'Wonokromo', 'Selatan',
        'Jl. Ketintang 1 No.5A, Wonokromo, Kec. Wonokromo, Surabaya, Jawa Timur 60253', '+62 31 8285050',
        -7.306879, 112.727147,
        [NearestVendor('k4', 0.3), NearestVendor('s5', 2.1), NearestVendor('m2', 10.9), NearestVendor('a3', 3.7), NearestVendor('c4', 2.9)]),
    RecipientInstitution('pen-14', 'Panti Asuhan Sumber Kasih', _pa, 'Karang Pilang', 'Selatan',
        'Jl. Raya Menganti No.81, Wiyung, Kec. Karangpilang, Surabaya, Jawa Timur 60223', '+62 897-8334-424',
        -7.313094, 112.706176,
        [NearestVendor('k2', 2.2), NearestVendor('s6', 3.5), NearestVendor('m2', 12.7), NearestVendor('a3', 6.9), NearestVendor('c4', 4.9)]),
    RecipientInstitution('pen-15', 'Panti Asuhan Yatim Darul Ilmi', _pa, 'Wonokromo', 'Selatan',
        'Jl. Karangrejo Sawah I No.1-3, Wonokromo, Kec. Wonokromo, Surabaya, Jawa Timur 60243', '+62 31 8291139',
        -7.305380, 112.733286,
        [NearestVendor('k4', 0.6), NearestVendor('s5', 1.3), NearestVendor('m2', 10.6), NearestVendor('a3', 2.8), NearestVendor('c4', 2.8)]),
    RecipientInstitution('pen-16', 'Griya Yatim & Dhuafa Rungkut', _pa, 'Gunung Anyar', 'Timur',
        'Jl. Raya Rungkut Mapan Blok FC No.4 Blk FD, Rungkut Tengah, Kec. Gn. Anyar, Surabaya, Jawa Timur 60293',
        '+62 881-1359-431', -7.334136, 112.775394,
        [NearestVendor('k7', 0.4), NearestVendor('s8', 1.1), NearestVendor('m3', 15.4), NearestVendor('a4', 2.5), NearestVendor('c5', 4.7)]),
    RecipientInstitution('pen-17', 'Panti Amanah Umat 3', _pa, 'Tambaksari', 'Timur',
        'Jl. Kapas Gading Madya IIIB No.4, Gading, Kec. Tambaksari, Surabaya, Jawa Timur 60134', '+62 813-3073-0631',
        -7.238861, 112.772941,
        [NearestVendor('k3', 6.3), NearestVendor('s9', 0.6), NearestVendor('m3', 4.3), NearestVendor('a5', 4.1), NearestVendor('c6', 2.5)]),
    RecipientInstitution('pen-18', 'Panti Asuhan Al Jabbar', _pa, 'Rungkut', 'Timur',
        'Jl. Penjaringan Tim. VI Blok PE No.9, Penjaringan Sari, Kec. Rungkut, Surabaya, Jawa Timur 60297',
        '+62 851-0511-1475', -7.319012, 112.784392,
        [NearestVendor('k8', 2.3), NearestVendor('s8', 1.8), NearestVendor('m3', 13.8), NearestVendor('a6', 2.1), NearestVendor('c5', 4.5)]),
    RecipientInstitution('pen-19', 'Panti Asuhan Assalafiyah', _pa, 'Rungkut', 'Timur',
        'Jl. Kedung Asem No.85 A, Kedung Baruk, Kec. Rungkut, Surabaya, Jawa Timur 60298', '+62 812-3123-6345',
        -7.317902, 112.775962,
        [NearestVendor('k7', 2.6), NearestVendor('s10', 1.3), NearestVendor('m3', 13.2), NearestVendor('a4', 1.6), NearestVendor('c5', 3.3)]),
    RecipientInstitution('pen-20', 'Panti Asuhan Bukti Kasih', _pa, 'Tenggilis Mejoyo', 'Timur',
        'Jl. Tenggilis Mejoyo Selatan V No.1, Surabaya, Jawa Timur 60299', '+62 852-3007-5000',
        -7.322615, 112.760559,
        [NearestVendor('k9', 2.2), NearestVendor('s10', 2.1), NearestVendor('m2', 13.3), NearestVendor('a4', 0.7), NearestVendor('c5', 2.2)]),
    RecipientInstitution('pen-21', 'Panti Asuhan Gema Yasiin', _pa, 'Tambaksari', 'Timur',
        'Jl. Kalikepiting No.165, RT.08/RW.05, Pacar Kembang, Kec. Tambaksari, Surabaya, Jawa Timur 60132',
        '+62 812-3371-2005', -7.263576, 112.775192,
        [NearestVendor('k10', 5.0), NearestVendor('s11', 3.0), NearestVendor('m3', 6.4), NearestVendor('a5', 1.4), NearestVendor('c7', 4.4)]),
    RecipientInstitution('pen-22', 'Panti Asuhan Maslahatul Ummah', _pa, 'Mulyorejo', 'Timur',
        'Jl. Manyar Sabrangan No.133, Manyar Sabrangan, Kec. Mulyorejo, Surabaya, Jawa Timur 60116', '+62 821-2009-824',
        -7.282123, 112.767273,
        [NearestVendor('k10', 2.7), NearestVendor('s10', 4.2), NearestVendor('m3', 8.0), NearestVendor('a5', 2.3), NearestVendor('c7', 1.5)]),
    RecipientInstitution('pen-23', 'Panti Asuhan Muhammadiyah Gersikan', _pa, 'Tambaksari', 'Timur',
        'Jl. Gersikan No.59, Ploso, Kec. Tambaksari, Surabaya, Jawa Timur 60133', '+62 856-0709-0226',
        -7.254940, 112.765009,
        [NearestVendor('k10', 5.2), NearestVendor('s9', 2.8), NearestVendor('m3', 4.5), NearestVendor('a5', 1.7), NearestVendor('c8', 2.8)]),
    RecipientInstitution('pen-24', 'Panti Asuhan Muhammadiyah Medokan Ayu', _pa, 'Rungkut', 'Timur',
        'Perum YKP, MA 1, Jl. Medokan Asri No.25 Blk P, Medokan Ayu, Kec. Rungkut, Surabaya, Jawa Timur 60295',
        '+62 852-2227-7207', -7.327191, 112.791827,
        [NearestVendor('k8', 1.5), NearestVendor('s8', 1.4), NearestVendor('m3', 15.4), NearestVendor('a6', 2.4), NearestVendor('c9', 3.5)]),
    RecipientInstitution('pen-25', 'Panti Asuhan Yatim Cahaya Insani', _pa, 'Gubeng', 'Timur',
        'Jl. Gubeng Kertajaya III No.3, Gubeng, Kec. Gubeng, Surabaya, Jawa Timur 60281', '+62 31 5022818',
        -7.277122, 112.751839,
        [NearestVendor('k10', 1.5), NearestVendor('s4', 4.1), NearestVendor('m2', 6.6), NearestVendor('a5', 2.6), NearestVendor('c10', 2.3)]),
    RecipientInstitution('pen-26', "Panti Asuhan Yatim Puteri 'Aisyiyah 1", _pa, 'Gubeng', 'Timur',
        'Jl. Barata Jaya XIX No.72, Baratajaya, Kec. Gubeng, Surabaya, Jawa Timur 60284', '+62 813-3574-5255',
        -7.303404, 112.758903,
        [NearestVendor('k6', 0.9), NearestVendor('s10', 1.9), NearestVendor('m2', 10.5), NearestVendor('a3', 1.3), NearestVendor('c5', 0.9)]),
    RecipientInstitution('pen-27', "Panti Yauma Karang Asem (Asrama Yatim & Dhu'afa)", _pa, 'Tambaksari', 'Timur',
        'Jl. Raya Karang Asem No.80, RT.04/RW.11, Ploso, Kec. Tambaksari, Surabaya, Jawa Timur 60133',
        '+62 853-2111-9009', -7.251745, 112.767552,
        [NearestVendor('k1', 5.6), NearestVendor('s9', 2.2), NearestVendor('m3', 4.4), NearestVendor('a5', 2.1), NearestVendor('c8', 2.9)]),
    RecipientInstitution('pen-28', 'Yayasan Panti Asuhan Sabilillah', _pa, 'Rungkut', 'Timur',
        'Perum YKP, Jl. Medokan Asri Timur IV No.13 blok E, Kali Rungkut, Kec. Rungkut, Surabaya, Jawa Timur 60293',
        '+62 31 8705574', -7.328282, 112.785803,
        [NearestVendor('k8', 0.9), NearestVendor('s8', 0.6), NearestVendor('m3', 15.1), NearestVendor('a6', 2.9), NearestVendor('c9', 4.3)]),
    RecipientInstitution('pen-29', 'Yayasan Yatim Piatu Kun Fayakun', _pa, 'Rungkut', 'Timur',
        'Jl. Pandugo Tim. I No.kav 07-08, Wonorejo, Kec. Rungkut, Surabaya, Jawa Timur 60297', '+62 821-3911-9338',
        -7.320409, 112.791676,
        [NearestVendor('k8', 2.3), NearestVendor('s8', 2.1), NearestVendor('m3', 14.5), NearestVendor('a6', 1.5), NearestVendor('c9', 4.0)]),
    RecipientInstitution('pen-30', 'Panti Asuhan Anak Yatim Rachmatulloh', _pa, 'Kenjeran', 'Utara',
        'Jl. Bulak Banteng Wetan Gg. VI No.16, Sidotopo Wetan, Kec. Kenjeran, Surabaya, Jawa Timur 60128',
        '+62 31 3760302', -7.221105, 112.762715,
        [NearestVendor('k3', 5.3), NearestVendor('s12', 1.5), NearestVendor('m4', 3.1), NearestVendor('a5', 6.6), NearestVendor('c6', 1.7)]),
    RecipientInstitution('pen-31', 'Panti Asuhan Muhammadiyah KH. Achmad Dahlan', _pa, 'Krembangan', 'Utara',
        'Jl. Tambak Asri No.202, Morokrembangan, Kec. Krembangan, Surabaya, Jawa Timur 60178', '+62 31 7499963',
        -7.237795, 112.713445,
        [NearestVendor('k3', 2.2), NearestVendor('s13', 3.0), NearestVendor('m1', 4.1), NearestVendor('a1', 8.0), NearestVendor('c3', 4.5)]),
    RecipientInstitution('pen-32', 'Panti Asuhan Muhammadiyah KH. Mas Mansyur 2', _pa, 'Pabean Cantian', 'Utara',
        'Jl. Sampoerna No.1, RT.008/RW.10, Krembangan Utara, Kec. Pabean Cantian, Surabaya, Jawa Timur 60163',
        '+62 857-3142-4551', -7.231497, 112.734128,
        [NearestVendor('k3', 0.9), NearestVendor('s14', 2.7), NearestVendor('m1', 1.0), NearestVendor('a5', 6.8), NearestVendor('c8', 2.8)]),
    RecipientInstitution('pen-33', 'Panti Asuhan Muhammadiyah Kenjeran', _pa, 'Kenjeran', 'Utara',
        'Jl. Tambak Wedi Baru No.77, Tambak Wedi, Kec. Kenjeran, Surabaya, Jawa Timur 60126', '+62 31 3721589',
        -7.217957, 112.773567,
        [NearestVendor('k3', 6.9), NearestVendor('s12', 3.0), NearestVendor('m4', 4.7), NearestVendor('a5', 7.1), NearestVendor('c6', 3.0)]),
    RecipientInstitution('pen-34', 'Panti Asuhan Muhammadiyah Semampir', _pa, 'Semampir', 'Utara',
        'Jl. Wonokusumo Wetan No.3, Wonokusumo, Kec. Semampir, Surabaya, Jawa Timur 60154', '+62 851-6102-3312',
        -7.223105, 112.753843,
        [NearestVendor('k3', 4.0), NearestVendor('s12', 0.6), NearestVendor('m4', 1.9), NearestVendor('a5', 6.5), NearestVendor('c6', 1.3)]),
    RecipientInstitution('pen-35', 'Panti Asuhan PPAY Al-Amal', _pa, 'Semampir', 'Utara',
        'Jl. Wonokusumo No.90, RT.003/RW.06, Pegirian, Kec. Semampir, Surabaya, Jawa Timur 60153', '',
        -7.224003, 112.753755,
        [NearestVendor('k3', 3.9), NearestVendor('s12', 0.5), NearestVendor('m4', 1.8), NearestVendor('a5', 6.4), NearestVendor('c6', 1.2)]),
    RecipientInstitution('pen-36', 'Panti Asuhan Rodhiyatul Jannah', _pa, 'Kenjeran', 'Utara',
        'Jalan Muhammad Noer No.220, Tanah Kali Kedinding, Kec. Kenjeran, Surabaya, Jawa Timur 60129',
        '+62 819-3881-8668', -7.231260, 112.773780,
        [NearestVendor('k3', 6.5), NearestVendor('s9', 1.3), NearestVendor('m4', 4.3), NearestVendor('a5', 5.2), NearestVendor('c6', 2.4)]),
    RecipientInstitution('pen-37', 'Griya Usia Lanjut Santo Yosef', _pw, 'Sambikerep', 'Barat',
        'Jl. Raya Jelidro II No.33A, Sambikerep, Surabaya, Jawa Timur 60185', '+62 31 7442342',
        -7.270663, 112.662042,
        [NearestVendor('k1', 9.8), NearestVendor('s1', 3.6), NearestVendor('m1', 12.6), NearestVendor('a1', 0.7), NearestVendor('c1', 3.5)]),
    RecipientInstitution('pen-38', 'Panti Werdha Usia (PWU) Undaan', _pw, 'Genteng', 'Pusat',
        'Jl. Undaan Kulon No.7, Peneleh, Kec. Genteng, Surabaya, Jawa Timur 60274', '+62 31 5345054',
        -7.254820, 112.742944,
        [NearestVendor('k1', 2.1), NearestVendor('s14', 1.7), NearestVendor('m2', 3.2), NearestVendor('a5', 3.7), NearestVendor('c8', 1.9)]),
    RecipientInstitution('pen-39', 'Panti Werda Usia Anugerah', _pw, 'Dukuh Pakis', 'Selatan',
        'Jl. Dukuh Kupang Barat XXIV No.11, Dukuh Kupang, Kec. Dukuhpakis, Surabaya, Jawa Timur 60225',
        '+62 31 5688893', -7.277654, 112.708937,
        [NearestVendor('k1', 4.3), NearestVendor('s3', 1.5), NearestVendor('m2', 8.0), NearestVendor('a1', 6.3), NearestVendor('c3', 1.4)]),
    RecipientInstitution('pen-40', 'Panti Werdha Surya', _pw, 'Wonocolo', 'Selatan',
        'Jl. Jemur Andayani XVII No.19, Siwalankerto, Kec. Wonocolo, Surabaya, Jawa Timur 60237', '+62 858-8802-2475',
        -7.330403, 112.738720,
        [NearestVendor('k9', 1.1), NearestVendor('s5', 3.6), NearestVendor('m2', 14.1), NearestVendor('a4', 4.0), NearestVendor('c5', 4.0)]),
    RecipientInstitution('pen-41', 'UPTD Griya Wreda Jambangan (Pemkot)', _pw, 'Jambangan', 'Selatan',
        'Jl. Jambangan Baru Tol No.15a, Jambangan, Kec. Jambangan, Surabaya, Jawa Timur 60232', '',
        -7.317715, 112.717829,
        [NearestVendor('k2', 1.6), NearestVendor('s6', 2.9), NearestVendor('m2', 12.7), NearestVendor('a3', 5.6), NearestVendor('c4', 4.7)]),
    RecipientInstitution('pen-42', 'Panti Werdha Hargodedali', _pw, 'Sukolilo', 'Timur',
        'Jl. Manyar Kartika IX No.22-24, Menur Pumpungan, Kec. Sukolilo, Surabaya, Jawa Timur 60118',
        '+62 813-2888-7758', -7.290201, 112.767660,
        [NearestVendor('k6', 2.3), NearestVendor('s10', 3.0), NearestVendor('m3', 9.1), NearestVendor('a3', 2.6), NearestVendor('c7', 0.8)]),
    RecipientInstitution('pen-43', 'Rusun Bandarejo', _rs, 'Benowo', 'Barat',
        'Jl. Bandarejo, Sememi, Kec. Benowo, Surabaya 60198', '',
        -7.253961, 112.643723,
        [NearestVendor('k1', 12.1), NearestVendor('s1', 2.5), NearestVendor('m1', 14.3), NearestVendor('a1', 3.8), NearestVendor('c1', 0.1)]),
    RecipientInstitution('pen-44', 'Rusunawa Romokalisari', _rs, 'Benowo', 'Barat',
        'Jl. Rusun Romokalisari, Romokalisari, Benowo, Surabaya, Jawa Timur 60192', '',
        -7.198357, 112.663214,
        [NearestVendor('k3', 10.8), NearestVendor('s1', 11.0), NearestVendor('m1', 12.2), NearestVendor('a2', 8.7), NearestVendor('c2', 7.3)]),
    RecipientInstitution('pen-45', 'Rusun Urip Sumoharjo (Keputran Kejambon)', _rs, 'Genteng', 'Pusat',
        'Jl. Keputran Kejambon I No.70, Embong Kaliasin, Kec. Genteng, Surabaya, Jawa Timur 60271', '',
        -7.275084, 112.741693,
        [NearestVendor('k10', 2.1), NearestVendor('s4', 2.7), NearestVendor('m2', 6.1), NearestVendor('a3', 3.6), NearestVendor('c4', 2.7)]),
    RecipientInstitution('pen-46', 'Rusunawa Gunungsari', _rs, 'Wonokromo', 'Selatan',
        'Jl. Gunungsari No.7, RW.9, Sawunggaling, Kec. Wonokromo, Surabaya, Jawa Timur 60242', '',
        -7.302779, 112.726719,
        [NearestVendor('k4', 0.6), NearestVendor('s5', 2.3), NearestVendor('m2', 10.3), NearestVendor('a3', 3.6), NearestVendor('c4', 2.3)]),
    RecipientInstitution('pen-47', 'Rusunawa Jambangan I', _rs, 'Jambangan', 'Selatan',
        'Jl. Jambangan Baru Sel. Raya, Jambangan, Kec. Jambangan, Surabaya 60232', '',
        -7.321533, 112.717280,
        [NearestVendor('k2', 1.1), NearestVendor('s6', 2.4), NearestVendor('m2', 13.3), NearestVendor('a3', 6.0), NearestVendor('c4', 5.2)]),
    RecipientInstitution('pen-48', 'Rusunawa Siwalankerto Selatan', _rs, 'Wonocolo', 'Selatan',
        'Jl. Siwalankerto Selatan, Siwalankerto, Kec. Wonocolo, Surabaya 60236', '',
        -7.344160, 112.739760,
        [NearestVendor('k5', 1.7), NearestVendor('s6', 4.3), NearestVendor('m2', 16.1), NearestVendor('a4', 5.0), NearestVendor('c5', 5.6)]),
    RecipientInstitution('pen-49', 'Rusunawa Warugunung', _rs, 'Karang Pilang', 'Selatan',
        'Jl. Mastrip 9 No.8-10, Warugunung, Kec. Karangpilang, Surabaya 60221', '',
        -7.341121, 112.666026,
        [NearestVendor('k2', 6.9), NearestVendor('s2', 2.6), NearestVendor('m2', 19.0), NearestVendor('a1', 10.6), NearestVendor('c4', 11.8)]),
    RecipientInstitution('pen-50', 'Rusunawa Keputih', _rs, 'Sukolilo', 'Timur',
        'Rusunawa Keputih, Keputih, Kec. Sukolilo, Surabaya', '',
        -7.297851, 112.805477,
        [NearestVendor('k8', 6.1), NearestVendor('s10', 5.5), NearestVendor('m3', 13.0), NearestVendor('a6', 2.4), NearestVendor('c9', 5.6)]),
    RecipientInstitution('pen-51', 'Rusunawa Penjaringan Sari', _rs, 'Rungkut', 'Timur',
        'Rusun Blok C, Jl. Penjaringan Sari No.209, Penjaringan Sari, Kec. Rungkut, Surabaya, Jawa Timur 60297', '',
        -7.320898, 112.783870,
        [NearestVendor('k8', 2.0), NearestVendor('s8', 1.5), NearestVendor('m3', 14.1), NearestVendor('a6', 2.3), NearestVendor('c5', 4.5)]),
    RecipientInstitution('pen-52', 'Rusunawa Wonorejo', _rs, 'Rungkut', 'Timur',
        'Rusunawa Wonorejo WD No.407, Wonorejo, Kec. Rungkut, Surabaya, Jawa Timur 60297', '',
        -7.309368, 112.790737,
        [NearestVendor('k8', 3.8), NearestVendor('s10', 3.0), NearestVendor('m3', 13.0), NearestVendor('a6', 0.9), NearestVendor('c7', 4.9)]),
    RecipientInstitution('pen-53', 'Rusun Pesapen', _rs, 'Krembangan', 'Utara',
        'Jl. Pesapen Selatan No.27, Krembangan Sel., Kec. Krembangan, Surabaya 60175', '',
        -7.233542, 112.731304,
        [NearestVendor('k3', 0.4), NearestVendor('s14', 2.4), NearestVendor('m1', 1.4), NearestVendor('a5', 6.9), NearestVendor('c8', 3.0)]),
    RecipientInstitution('pen-54', 'Rusun Randu', _rs, 'Kenjeran', 'Utara',
        'Jl. Rusun Randu, Sidotopo Wetan, Kec. Kenjeran, Surabaya 60128', '',
        -7.227233, 112.764912,
        [NearestVendor('k3', 5.3), NearestVendor('s12', 1.5), NearestVendor('m4', 3.1), NearestVendor('a5', 5.7), NearestVendor('c6', 1.3)]),
    RecipientInstitution('pen-55', 'Rusunawa Dupak Bangunrejo', _rs, 'Krembangan', 'Utara',
        'Jl. Dupak Bangunrejo 2, Dupak, Kec. Krembangan, Surabaya 60179', '',
        -7.239872, 112.716289,
        [NearestVendor('k3', 1.9), NearestVendor('s13', 2.5), NearestVendor('m1', 3.7), NearestVendor('a5', 8.1), NearestVendor('c3', 4.3)]),
    RecipientInstitution('pen-56', 'Rusunawa Indrapura', _rs, 'Pabean Cantian', 'Utara',
        'Jl. Indrapura No.135, Perak Tim., Kec. Pabean Cantian, Surabaya 60164', '',
        -7.232116, 112.731013,
        [NearestVendor('k3', 0.6), NearestVendor('s14', 2.6), NearestVendor('m1', 1.4), NearestVendor('a5', 7.0), NearestVendor('c8', 3.1)]),
    RecipientInstitution('pen-57', 'Rusunawa Tanah Merah 1 & 2', _rs, 'Kenjeran', 'Utara',
        'Rusun Tanah Merah 1&2, RT13 RW04, Jl. Tanah Merah V, Tanah Kali Kedinding, Kec. Kenjeran, Surabaya, Jawa Timur 60129',
        '', -7.226747, 112.769615,
        [NearestVendor('k3', 6.0), NearestVendor('s9', 2.1), NearestVendor('m4', 3.8), NearestVendor('a5', 5.8), NearestVendor('c6', 1.9)]),
  ];

  /// Tabel "Contoh Produk" dokumen tim. Hanya paket fidyah yang punya harga acuan.
  static const productExamples = <DirectoryProductExample>[
    DirectoryProductExample(
      name: 'Paket Fidyah Makan (1 hari)',
      feature: 'Fidyah',
      category: VendorCategory.katering,
      contents:
          'Makanan siap santap (nasi + lauk) untuk 1 orang miskin per 1 hari utang puasa. Contoh isi: 2 nasi kotak (makan siang + makan malam).',
      price: 65000,
      basis:
          'Menurut dokumen tim: patokan nilai fidyah BAZNAS 2026 Rp65.000 per hari per orang. Belum dipakai di kalkulator fidyah aplikasi.',
    ),
    DirectoryProductExample(
      name: 'Nasi Kotak Makan Siang',
      feature: 'Donasi',
      category: VendorCategory.katering,
      contents: 'Per porsi, dipesan sesuai jumlah penghuni.',
    ),
    DirectoryProductExample(
      name: 'Paket Sembako',
      feature: 'Donasi',
      category: VendorCategory.sembako,
      contents: 'Beras, minyak, gula, telur (isi menyesuaikan vendor).',
    ),
    DirectoryProductExample(
      name: 'Paket Takjil Kurma',
      feature: 'Donasi',
      category: VendorCategory.kurma,
      contents: 'Kurma kemasan untuk buka puasa.',
    ),
    DirectoryProductExample(
      name: 'Paket Alat Tulis Sekolah',
      feature: 'Donasi',
      category: VendorCategory.atk,
      contents: 'Buku tulis, pensil, pulpen, penggaris.',
    ),
    DirectoryProductExample(
      name: 'Seragam Sekolah',
      feature: 'Donasi',
      category: VendorCategory.konveksi,
      contents: 'Seragam SD/SMP/SMA sesuai ukuran anak panti.',
    ),
  ];

  static const regions = ['Barat', 'Pusat', 'Selatan', 'Timur', 'Utara'];

  /// 31 kecamatan Kota Surabaya (scope aplikasi: Surabaya saja).
  static const districts = [
    'Asemrowo', 'Benowo', 'Bubutan', 'Bulak', 'Dukuh Pakis', 'Gayungan', 'Genteng', 'Gubeng',
    'Gunung Anyar', 'Jambangan', 'Karang Pilang', 'Kenjeran', 'Krembangan', 'Lakarsantri',
    'Mulyorejo', 'Pabean Cantian', 'Pakal', 'Rungkut', 'Sambikerep', 'Sawahan', 'Semampir',
    'Simokerto', 'Sukolilo', 'Sukomanunggal', 'Tambaksari', 'Tandes', 'Tegalsari',
    'Tenggilis Mejoyo', 'Wiyung', 'Wonocolo', 'Wonokromo',
  ];

  /// Koordinat pusat tiap kecamatan Surabaya (fallback untuk UMKM baru sebelum GPS toko disimpan).
  static const districtCoordinates = <String, ({double lat, double lng})>{
    'Asemrowo': (lat: -7.2356, lng: 112.6917),
    'Benowo': (lat: -7.2242, lng: 112.6335),
    'Bubutan': (lat: -7.2464, lng: 112.7318),
    'Bulak': (lat: -7.2246, lng: 112.7859),
    'Dukuh Pakis': (lat: -7.2896, lng: 112.7073),
    'Gayungan': (lat: -7.3341, lng: 112.7259),
    'Genteng': (lat: -7.2607, lng: 112.7437),
    'Gubeng': (lat: -7.2725, lng: 112.7568),
    'Gunung Anyar': (lat: -7.3396, lng: 112.7897),
    'Jambangan': (lat: -7.3237, lng: 112.7124),
    'Karang Pilang': (lat: -7.3338, lng: 112.6901),
    'Kenjeran': (lat: -7.2225, lng: 112.7736),
    'Krembangan': (lat: -7.2271, lng: 112.7219),
    'Lakarsantri': (lat: -7.3065, lng: 112.6529),
    'Mulyorejo': (lat: -7.2669, lng: 112.7885),
    'Pabean Cantian': (lat: -7.2233, lng: 112.7369),
    'Pakal': (lat: -7.2357, lng: 112.6111),
    'Rungkut': (lat: -7.3203, lng: 112.7757),
    'Sambikerep': (lat: -7.2735, lng: 112.6744),
    'Sawahan': (lat: -7.2711, lng: 112.7204),
    'Semampir': (lat: -7.2189, lng: 112.7485),
    'Simokerto': (lat: -7.2414, lng: 112.7524),
    'Sukolilo': (lat: -7.2893, lng: 112.7949),
    'Sukomanunggal': (lat: -7.2649, lng: 112.6956),
    'Tambaksari': (lat: -7.2535, lng: 112.7689),
    'Tandes': (lat: -7.2598, lng: 112.6657),
    'Tegalsari': (lat: -7.2708, lng: 112.7309),
    'Tenggilis Mejoyo': (lat: -7.3176, lng: 112.7544),
    'Wiyung': (lat: -7.3095, lng: 112.6939),
    'Wonocolo': (lat: -7.3168, lng: 112.7376),
    'Wonokromo': (lat: -7.2916, lng: 112.7376),
  };

  static ({double lat, double lng})? coordsForCity(String city) {
    final lower = city.toLowerCase();
    for (final e in districtCoordinates.entries) {
      if (lower.contains(e.key.toLowerCase())) return e.value;
    }
    if (lower.contains('surabaya')) return (lat: -7.2575, lng: 112.7521);
    return null;
  }

  static RecipientInstitution? recipientById(String id) {
    for (final r in recipients) {
      if (r.id == id) return r;
    }
    return null;
  }

  static RecipientInstitution? recipientByName(String name) {
    for (final r in recipients) {
      if (r.name == name) return r;
    }
    return null;
  }

  static DirectoryVendor? vendorById(String id) {
    for (final v in vendors) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// Vendor terdekat untuk lembaga [r] pada kategori [c].
  static (DirectoryVendor, double)? nearestOf(RecipientInstitution r, VendorCategory c) {
    for (final n in r.nearest) {
      final v = vendorById(n.vendorId);
      if (v != null && v.category == c) return (v, n.roadKm);
    }
    return null;
  }

  /// Lembaga yang menjadikan vendor [vendorId] sebagai vendor terdekat di kategorinya, urut jarak.
  static List<(RecipientInstitution, double)> servedBy(String vendorId) {
    final list = [
      for (final r in recipients)
        for (final n in r.nearest)
          if (n.vendorId == vendorId) (r, n.roadKm),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return list;
  }

  static List<DirectoryProductExample> examplesFor(VendorCategory c) =>
      [for (final p in productExamples) if (p.category == c) p];
}
