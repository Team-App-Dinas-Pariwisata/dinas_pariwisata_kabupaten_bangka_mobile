import '../models/form_models.dart';

FieldOption o(String label, dynamic value) => FieldOption(label, value);
FormFieldConfig f(String key, String label, {String type='text', bool required=false, String? placeholder, String? lookup, String? dependsOn, List<FieldOption> options=const [], dynamic defaultValue, num? min, num? max}) =>
    FormFieldConfig(key:key,label:label,type:type,required:required,placeholder:placeholder,lookup:lookup,dependsOn:dependsOn,options:options,defaultValue:defaultValue,min:min,max:max);

final Map<String, ResourceConfig> resourceConfigs = {
  'berita': ResourceConfig(key:'berita', label:'Berita', titleKeys:const ['judul'], fields:[
    f('kategori_berita_id','Kategori Berita',type:'select',required:true,lookup:'kategori-berita'),
    f('judul','Judul',required:true), f('subjudul','Subjudul'), f('ringkasan','Ringkasan',type:'textarea'),
    f('isi','Isi Berita',type:'textarea',required:true), f('penulis_tampil','Nama Penulis'), f('sumber_nama','Nama Sumber'),
    f('sumber_url','Tautan Sumber',type:'url'), f('foto_utama','Foto Utama',type:'image'), f('foto_alt','Teks Alternatif Foto'),
    f('kata_kunci','Kata Kunci'), f('headline','Jadikan Headline',type:'checkbox'), f('urutan_tampil','Urutan Tampil',type:'number'),
    f('dipublikasikan','Dipublikasikan',type:'checkbox'), f('tanggal_publikasi','Tanggal Publikasi',type:'datetime-local'),
    f('aktif','Aktif',type:'checkbox',defaultValue:true),
  ]),
  'acara': ResourceConfig(key:'acara', label:'Acara', titleKeys:const ['nama_acara'], fields:[
    f('kategori_acara_id','Kategori Acara',type:'select',required:true,lookup:'kategori-acara'), f('nama_acara','Nama Acara',required:true),
    f('ringkasan','Ringkasan',type:'textarea'), f('deskripsi','Deskripsi',type:'textarea',required:true),
    f('tanggal_mulai','Tanggal Mulai',type:'datetime-local',required:true), f('tanggal_selesai','Tanggal Selesai',type:'datetime-local',required:true),
    f('sepanjang_hari','Sepanjang Hari',type:'checkbox'),
    f('status_acara','Status Acara',type:'select',defaultValue:'Dijadwalkan',options:[o('Dijadwalkan','Dijadwalkan'),o('Berlangsung','Berlangsung'),o('Selesai','Selesai'),o('Ditunda','Ditunda'),o('Dibatalkan','Dibatalkan')]),
    f('jenis_pelaksanaan','Jenis Pelaksanaan',type:'select',defaultValue:'Luring',options:[o('Luring','Luring'),o('Daring','Daring'),o('Hibrida','Hibrida')]),
    f('nama_lokasi','Nama Lokasi'), f('alamat','Alamat',type:'textarea'), f('tautan_daring','Tautan Daring',type:'url'), f('penyelenggara','Penyelenggara'),
    f('narahubung_nama','Nama Narahubung'), f('narahubung_telepon','Telepon Narahubung'), f('narahubung_email','Email Narahubung',type:'email'),
    f('memerlukan_pendaftaran','Memerlukan Pendaftaran',type:'checkbox'), f('tautan_pendaftaran','Tautan Pendaftaran',type:'url'),
    f('tanggal_buka_pendaftaran','Buka Pendaftaran',type:'datetime-local'), f('tanggal_tutup_pendaftaran','Tutup Pendaftaran',type:'datetime-local'),
    f('kuota','Kuota',type:'number'), f('gratis','Gratis',type:'checkbox',defaultValue:true), f('harga_mulai','Harga Mulai',type:'number'), f('harga_sampai','Harga Sampai',type:'number'),
    f('syarat_ketentuan','Syarat & Ketentuan',type:'textarea'), f('foto_utama','Foto Utama',type:'image'), f('foto_alt','Teks Alternatif Foto'),
    f('video_url','URL Video',type:'url'), f('kata_kunci','Kata Kunci'), f('unggulan','Acara Unggulan',type:'checkbox'), f('urutan_tampil','Urutan Tampil',type:'number'),
    f('dipublikasikan','Dipublikasikan',type:'checkbox'), f('tanggal_publikasi','Tanggal Publikasi',type:'datetime-local'), f('aktif','Aktif',type:'checkbox',defaultValue:true),
  ]),
  'tempat-wisata': ResourceConfig(key:'tempat-wisata', label:'Tempat Wisata', titleKeys:const ['nama_tempat'], fields:[
    f('nama_tempat','Nama Tempat Wisata',required:true), f('kategori_wisata_id','Kategori Wisata',type:'select',required:true,lookup:'kategori-wisata'),
    f('nama_pengelola','Nama Pengelola'), f('jenis_pengelola','Jenis Pengelola',type:'select',defaultValue:'Masyarakat',options:[o('Pemerintah','Pemerintah'),o('BUMN/BUMD','BUMN/BUMD'),o('Swasta','Swasta'),o('Komunitas','Komunitas'),o('Masyarakat','Masyarakat'),o('Perorangan','Perorangan'),o('Lainnya','Lainnya')]),
    f('deskripsi_singkat','Deskripsi Singkat',type:'textarea'), f('deskripsi','Deskripsi Lengkap',type:'textarea'), f('sejarah','Sejarah',type:'textarea'), f('daya_tarik_utama','Daya Tarik Utama',type:'textarea'),
    f('alamat','Alamat',type:'textarea',required:true), f('kecamatan_id','Kecamatan',type:'select',lookup:'kecamatan'), f('kelurahan_id','Desa/Kelurahan',type:'select',lookup:'kelurahan',dependsOn:'kecamatan_id'), f('kode_pos','Kode Pos'),
    f('latitude','Latitude',type:'number',min:-90,max:90), f('longitude','Longitude',type:'number',min:-180,max:180), f('telepon','Telepon'), f('whatsapp','WhatsApp'), f('email','Email',type:'email'),
    f('website','Website',type:'url'), f('instagram','Instagram'), f('facebook','Facebook'), f('tiktok','TikTok'),
    f('harga_tiket_domestik_dewasa','Tiket Domestik Dewasa',type:'number',min:0), f('harga_tiket_domestik_anak','Tiket Domestik Anak',type:'number',min:0), f('harga_tiket_mancanegara','Tiket Mancanegara',type:'number',min:0), f('biaya_parkir','Biaya Parkir'),
    f('waktu_kunjungan_terbaik','Waktu Kunjungan Terbaik'), f('durasi_kunjungan','Durasi Kunjungan'), f('durasi_kunjungan_menit','Durasi (menit)',type:'number',min:0),
    f('cocok_anak','Cocok untuk Anak',type:'checkbox'), f('cocok_keluarga','Cocok untuk Keluarga',type:'checkbox',defaultValue:true), f('ramah_lansia','Ramah Lansia',type:'checkbox'),
    f('tingkat_kesulitan_akses','Tingkat Kesulitan Akses',type:'select',defaultValue:'Sedang',options:[o('Sangat Mudah','Sangat Mudah'),o('Mudah','Mudah'),o('Sedang','Sedang'),o('Sulit','Sulit'),o('Sangat Sulit','Sangat Sulit')]),
    f('akses_transportasi','Akses Transportasi',type:'textarea'), f('aksesibilitas','Aksesibilitas',type:'textarea'), f('peraturan_pengunjung','Peraturan Pengunjung',type:'textarea'), f('informasi_keselamatan','Informasi Keselamatan',type:'textarea'), f('kontak_darurat','Kontak Darurat'),
    f('fasilitas_ids','Fasilitas Wisata',type:'multicheck',lookup:'fasilitas-wisata'), f('foto_utama','Foto Utama',type:'image'), f('video_url','URL Video',type:'url'), f('virtual_tour_url','URL Virtual Tour',type:'url'), f('unggulan','Destinasi Unggulan',type:'checkbox'), f('urutan_tampil','Urutan Tampil',type:'number',defaultValue:0,min:0),
    f('dipublikasikan','Dipublikasikan',type:'checkbox'), f('tanggal_publikasi','Tanggal Publikasi',type:'datetime-local'), f('aktif','Aktif',type:'checkbox',defaultValue:true),
  ]),
  'hotel': ResourceConfig(key:'hotel', label:'Hotel', titleKeys:const ['nama_hotel'], fields:[
    f('nama_hotel','Nama Hotel',required:true), f('jenis_hotel_id','Jenis Hotel',type:'select',required:true,lookup:'jenis-hotel'), f('klasifikasi_bintang','Klasifikasi Bintang',type:'number',min:0,max:5), f('nama_pengelola','Nama Pengelola'),
    f('deskripsi_singkat','Deskripsi Singkat',type:'textarea'), f('deskripsi','Deskripsi Lengkap',type:'textarea'), f('alamat','Alamat',type:'textarea',required:true), f('kecamatan_id','Kecamatan',type:'select',lookup:'kecamatan'), f('kelurahan_id','Desa/Kelurahan',type:'select',lookup:'kelurahan',dependsOn:'kecamatan_id'), f('kode_pos','Kode Pos'),
    f('latitude','Latitude',type:'number',min:-90,max:90), f('longitude','Longitude',type:'number',min:-180,max:180), f('telepon','Telepon'), f('whatsapp','WhatsApp'), f('email','Email',type:'email'), f('website','Website',type:'url'), f('instagram','Instagram'), f('facebook','Facebook'),
    f('jam_check_in','Jam Check-in',type:'time'), f('jam_check_out','Jam Check-out',type:'time'), f('jumlah_kamar','Jumlah Kamar',type:'number',min:0), f('harga_mulai','Harga Mulai',type:'number',min:0), f('harga_sampai','Harga Sampai',type:'number',min:0),
    f('informasi_reservasi','Informasi Reservasi',type:'textarea'), f('kebijakan_hotel','Kebijakan Hotel',type:'textarea'), f('aksesibilitas','Aksesibilitas',type:'textarea'), f('nomor_izin_usaha','Nomor Izin Usaha'), f('nomor_sertifikat_chse','Nomor Sertifikat CHSE'),
    f('fasilitas_ids','Fasilitas Hotel',type:'multicheck',lookup:'fasilitas-hotel'), f('foto_utama','Foto Utama',type:'image'), f('video_url','URL Video',type:'url'), f('unggulan','Hotel Unggulan',type:'checkbox'), f('urutan_tampil','Urutan Tampil',type:'number',defaultValue:0,min:0), f('dipublikasikan','Dipublikasikan',type:'checkbox'), f('tanggal_publikasi','Tanggal Publikasi',type:'datetime-local'), f('aktif','Aktif',type:'checkbox',defaultValue:true),
  ]),
  'kuliner': ResourceConfig(key:'kuliner', label:'Kuliner', titleKeys:const ['nama_usaha'], fields:[
    f('nama_usaha','Nama Usaha Kuliner',required:true), f('kategori_kuliner_id','Kategori Kuliner',type:'select',required:true,lookup:'kategori-kuliner'), f('nama_pemilik','Nama Pemilik/Pengelola'),
    f('deskripsi_singkat','Deskripsi Singkat',type:'textarea'), f('deskripsi','Deskripsi Lengkap',type:'textarea'), f('menu_unggulan','Menu Unggulan',type:'textarea'), f('cita_rasa_khas','Cita Rasa Khas',type:'textarea'),
    f('alamat','Alamat',type:'textarea',required:true), f('kecamatan_id','Kecamatan',type:'select',lookup:'kecamatan'), f('kelurahan_id','Desa/Kelurahan',type:'select',lookup:'kelurahan',dependsOn:'kecamatan_id'), f('kode_pos','Kode Pos'),
    f('latitude','Latitude',type:'number',min:-90,max:90), f('longitude','Longitude',type:'number',min:-180,max:180), f('telepon','Telepon'), f('whatsapp','WhatsApp'), f('email','Email',type:'email'), f('website','Website',type:'url'), f('instagram','Instagram'), f('facebook','Facebook'), f('tiktok','TikTok'),
    f('harga_mulai','Harga Mulai',type:'number',min:0), f('harga_sampai','Harga Sampai',type:'number',min:0), f('kapasitas_pengunjung','Kapasitas Pengunjung',type:'number',min:0),
    f('tersedia_dine_in','Dine-in',type:'checkbox',defaultValue:true), f('tersedia_takeaway','Takeaway',type:'checkbox',defaultValue:true), f('tersedia_delivery','Delivery',type:'checkbox'), f('menerima_reservasi','Menerima Reservasi',type:'checkbox'),
    f('status_halal','Status Halal',type:'select',defaultValue:'Belum Diketahui',options:[o('Belum Diketahui','Belum Diketahui'),o('Halal Bersertifikat','Halal Bersertifikat'),o('Klaim Halal','Klaim Halal'),o('Tidak Halal','Tidak Halal'),o('Proses Sertifikasi','Proses Sertifikasi')]),
    f('nomor_sertifikat_halal','Nomor Sertifikat Halal'), f('nomor_pirt','Nomor PIRT'), f('nomor_nib','Nomor NIB'), f('metode_pembayaran','Metode Pembayaran',type:'textarea'),
    f('fasilitas_ids','Fasilitas Kuliner',type:'multicheck',lookup:'fasilitas-kuliner'), f('foto_utama','Foto Utama',type:'image'), f('video_url','URL Video',type:'url'), f('unggulan','Kuliner Unggulan',type:'checkbox'), f('urutan_tampil','Urutan Tampil',type:'number',defaultValue:0,min:0), f('dipublikasikan','Dipublikasikan',type:'checkbox'), f('tanggal_publikasi','Tanggal Publikasi',type:'datetime-local'), f('aktif','Aktif',type:'checkbox',defaultValue:true),
  ]),
  'satwa-endemik': ResourceConfig(key:'satwa-endemik', label:'Satwa Endemik', titleKeys:const ['nama_umum','nama_ilmiah'], fields:[
    f('nama_umum','Nama Umum',required:true), f('nama_lokal','Nama Lokal'), f('nama_ilmiah','Nama Ilmiah',required:true), f('kingdom','Kingdom',defaultValue:'Animalia'), f('filum','Filum'), f('kelas','Kelas'), f('ordo','Ordo'), f('famili','Famili'), f('genus','Genus'),
    f('status_endemisitas','Status Endemisitas',type:'select',defaultValue:'Endemik Regional',options:[o('Endemik Lokal','Endemik Lokal'),o('Endemik Regional','Endemik Regional'),o('Asli/Native','Asli/Native'),o('Migran','Migran'),o('Introduksi','Introduksi')]),
    f('wilayah_endemik','Wilayah Endemik'), f('status_konservasi_id','Status Konservasi',type:'select',lookup:'status-konservasi'), f('status_perlindungan_indonesia','Status Perlindungan Indonesia'), f('nomor_peraturan_perlindungan','Nomor/Peraturan Perlindungan'),
    f('deskripsi_singkat','Deskripsi Singkat',type:'textarea'), f('deskripsi','Deskripsi Lengkap',type:'textarea'), f('ciri_fisik','Ciri Fisik',type:'textarea'), f('habitat','Habitat',type:'textarea'), f('persebaran','Persebaran',type:'textarea'), f('makanan','Makanan',type:'textarea'), f('perilaku','Perilaku',type:'textarea'), f('reproduksi','Reproduksi',type:'textarea'), f('ancaman','Ancaman',type:'textarea'), f('upaya_konservasi','Upaya Konservasi',type:'textarea'), f('fakta_unik','Fakta Unik',type:'textarea'), f('panduan_pengamatan','Panduan Pengamatan',type:'textarea'), f('peringatan_interaksi','Peringatan Interaksi',type:'textarea'),
    f('foto_utama','Foto Utama',type:'image'), f('audio_url','URL Audio',type:'url'), f('video_url','URL Video',type:'url'), f('sumber_ringkas','Sumber Ringkas',type:'textarea'), f('unggulan','Satwa Unggulan',type:'checkbox'), f('urutan_tampil','Urutan Tampil',type:'number',defaultValue:0,min:0), f('dipublikasikan','Dipublikasikan',type:'checkbox'), f('tanggal_publikasi','Tanggal Publikasi',type:'datetime-local'), f('aktif','Aktif',type:'checkbox',defaultValue:true),
  ]),
};
